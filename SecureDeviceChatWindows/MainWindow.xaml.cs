using System;
using System.Collections.ObjectModel;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;

namespace SecureDeviceChat
{
    public partial class MainWindow : Window
    {
        private ObservableCollection<Device> _trustedDevices = new();
        private ObservableCollection<Device> _availableDevices = new();
        private ObservableCollection<Message> _messages = new();
        private Device? _selectedDevice;
        private DispatcherTimer? _refreshTimer;

        public MainWindow()
        {
            InitializeComponent();

            TrustedDeviceList.ItemsSource = _trustedDevices;
            DeviceList.ItemsSource = _availableDevices;
            MessagesList.ItemsSource = _messages;

            // Check if onboarding is complete
            if (!AppSettings.Default.IsOnboardingComplete)
            {
                ShowOnboarding();
            }
            else
            {
                // Check if certificate exists
                if (!CertificateService.Instance.IsCertificateAvailable)
                {
                    ShowOnboarding();
                }
                else
                {
                    Loaded += MainWindow_Loaded;
                }
            }
        }

        private async void MainWindow_Loaded(object sender, RoutedEventArgs e)
        {
            // Display current device info
            var fingerprint = CertificateService.Instance.CurrentFingerprint;
            CurrentDeviceFingerprint.Text = fingerprint ?? "No certificate";
            CurrentDeviceName.Text = Environment.MachineName;

            // Check if device is registered on server
            if (!string.IsNullOrEmpty(fingerprint))
            {
                var registeredDevice = await NetworkService.Instance.GetDeviceByFingerprintAsync(fingerprint);
                if (registeredDevice == null)
                {
                    // Device not registered on server, reset onboarding
                    MessageBox.Show("Device not registered on server. Please register again.", "Registration Required",
                        MessageBoxButton.OK, MessageBoxImage.Warning);
                    ResetOnboarding();
                    return;
                }

                // Save device ID
                MessagingService.Instance.SetDeviceId(registeredDevice.Id);
            }

            // Register if device ID not saved
            var deviceId = AppSettings.Default.DeviceId;
            if (string.IsNullOrEmpty(deviceId))
            {
                await RegisterCurrentDeviceAsync();
            }

            // Connect to server to show device as online
            MessagingService.Instance.ConnectToServerAsSelf();

            // Handle device deletion
            MessagingService.Instance.DeviceDeleted += OnDeviceDeleted;

            await RefreshDevicesAsync();

            // Start auto-refresh timer
            _refreshTimer = new DispatcherTimer
            {
                Interval = TimeSpan.FromSeconds(30)
            };
            _refreshTimer.Tick += async (s, args) => await RefreshDevicesAsync();
            _refreshTimer.Start();
        }

        private void OnDeviceDeleted()
        {
            // Device was deleted from server, reset onboarding
            MessageBox.Show("Your device has been removed from the server. Please register again.", "Device Removed",
                MessageBoxButton.OK, MessageBoxImage.Warning);
            ResetOnboarding();
        }

        private void ResetOnboarding()
        {
            AppSettings.Default.IsOnboardingComplete = false;
            AppSettings.Default.DeviceId = "";
            AppSettings.Default.Save();
            ShowOnboarding();
        }

        private async Task RegisterCurrentDeviceAsync()
        {
            try
            {
                var certService = CertificateService.Instance;
                if (!certService.IsCertificateAvailable)
                {
                    certService.GenerateCertificate();
                }

                var fingerprint = certService.CurrentFingerprint;
                var certificate = certService.GetCertificateForTransfer();

                if (fingerprint != null && certificate != null)
                {
                    var response = await NetworkService.Instance.RegisterDeviceAsync(
                        fingerprint,
                        Environment.MachineName,
                        certificate
                    );

                    if (!string.IsNullOrEmpty(response.id))
                    {
                        AppSettings.Default.DeviceId = response.id;
                        AppSettings.Default.Save();
                    }
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show($"Registration failed: {ex.Message}", "Error",
                    MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }

        private async Task RefreshDevicesAsync()
        {
            try
            {
                var currentFingerprint = CertificateService.Instance.CurrentFingerprint;
                var devices = await NetworkService.Instance.FetchDevicesAsync();

                // Get trusted device fingerprints
                var trustedFingerprints = AppSettings.Default.TrustedDevices ?? new System.Collections.Generic.List<string>();

                // Determine online devices (LastSeen within last 5 minutes)
                var onlineThreshold = DateTime.Now.AddMinutes(-5);

                // Filter out current device and categorize
                var otherDevices = devices
                    .Where(d => d.Fingerprint != currentFingerprint)
                    .Select(d => {
                        d.IsTrusted = trustedFingerprints.Contains(d.Fingerprint);
                        d.IsOnline = d.LastSeen > onlineThreshold;
                        return d;
                    })
                    .ToList();

                Application.Current.Dispatcher.Invoke(() =>
                {
                    _trustedDevices.Clear();
                    _availableDevices.Clear();

                    foreach (var device in otherDevices)
                    {
                        if (device.IsTrusted)
                        {
                            _trustedDevices.Add(device);
                        }
                        else
                        {
                            _availableDevices.Add(device);
                        }
                    }
                });
            }
            catch (Exception ex)
            {
                Console.WriteLine($"Failed to refresh devices: {ex.Message}");
            }
        }

        private void DeviceList_SelectionChanged(object sender, SelectionChangedEventArgs e)
        {
            if (sender is ListBox listBox)
            {
                _selectedDevice = listBox.SelectedItem as Device;
            }

            if (_selectedDevice != null)
            {
                ShowChatView();
                ConnectToDevice();
            }
            else
            {
                ShowEmptyState();
            }
        }

        private void ShowChatView()
        {
            if (_selectedDevice == null) return;

            EmptyState.Visibility = Visibility.Collapsed;
            ChatView.Visibility = Visibility.Visible;

            ChatHeaderName.Text = _selectedDevice.Name;
            ChatHeaderFingerprint.Text = _selectedDevice.Fingerprint;

            _messages.Clear();
        }

        private void ShowEmptyState()
        {
            EmptyState.Visibility = Visibility.Visible;
            ChatView.Visibility = Visibility.Collapsed;
        }

        private void ConnectToDevice()
        {
            if (_selectedDevice == null) return;

            MessagingService.Instance.Connect(_selectedDevice, OnMessageReceived);
        }

        private void OnMessageReceived(Message message)
        {
            // Add message to the list if it matches the current chat
            if (_selectedDevice != null &&
                (message.SenderFingerprint == _selectedDevice.Fingerprint ||
                 message.ReceiverFingerprint == _selectedDevice.Fingerprint))
            {
                _messages.Add(message);
                ScrollToBottom();
            }
        }

        private async void SendMessage_Click(object sender, RoutedEventArgs e)
        {
            await SendMessageAsync();
        }

        private async void MessageInput_KeyDown(object sender, System.Windows.Input.KeyEventArgs e)
        {
            if (e.Key == System.Windows.Input.Key.Enter)
            {
                await SendMessageAsync();
            }
        }

        private async Task SendMessageAsync()
        {
            if (_selectedDevice == null) return;

            var content = MessageInput.Text.Trim();
            if (string.IsNullOrEmpty(content)) return;

            MessageInput.Text = "";

            try
            {
                var message = await MessagingService.Instance.SendEncryptedMessageAsync(content, _selectedDevice);
                message.SenderFingerprint = CertificateService.Instance.CurrentFingerprint ?? "";
                _messages.Add(message);
                ScrollToBottom();
            }
            catch (Exception ex)
            {
                MessageBox.Show($"Failed to send message: {ex.Message}", "Error",
                    MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }

        private void ScrollToBottom()
        {
            Dispatcher.BeginInvoke(new Action(() =>
            {
                MessagesScrollViewer.ScrollToEnd();
            }), DispatcherPriority.Background);
        }

        private async void RefreshDevices_Click(object sender, RoutedEventArgs e)
        {
            await RefreshDevicesAsync();
        }

        private void Settings_Click(object sender, RoutedEventArgs e)
        {
            var settingsWindow = new SettingsWindow();
            settingsWindow.Owner = this;
            settingsWindow.ShowDialog();
        }

        private void TrustDevice_Click(object sender, RoutedEventArgs e)
        {
            if (sender is Button button && button.Tag is Device device)
            {
                // Add to trusted devices
                var trustedDevices = AppSettings.Default.TrustedDevices ?? new System.Collections.Generic.List<string>();
                if (!trustedDevices.Contains(device.Fingerprint))
                {
                    trustedDevices.Add(device.Fingerprint);
                    AppSettings.Default.TrustedDevices = trustedDevices;
                    AppSettings.Default.Save();
                }

                // Refresh the lists
                _ = RefreshDevicesAsync();
            }
        }

        private void ShowDeviceDetail_Click(object sender, RoutedEventArgs e)
        {
            if (_selectedDevice != null)
            {
                var detailWindow = new DeviceDetailWindow(_selectedDevice);
                detailWindow.Owner = this;
                detailWindow.ShowDialog();
            }
        }

        private void ShowOnboarding()
        {
            var onboardingWindow = new OnboardingWindow();
            // Note: Cannot set Owner here because MainWindow hasn't been shown yet
            if (onboardingWindow.ShowDialog() == true)
            {
                AppSettings.Default.IsOnboardingComplete = true;
                AppSettings.Default.Save();

                Loaded += MainWindow_Loaded;
            }
            else
            {
                Close();
            }
        }

        protected override void OnClosed(EventArgs e)
        {
            _refreshTimer?.Stop();
            MessagingService.Instance.DisconnectAll();
            MessagingService.Instance.DisconnectFromServer();
            MessagingService.Instance.DeviceDeleted -= OnDeviceDeleted;
            base.OnClosed(e);
        }
    }
}
