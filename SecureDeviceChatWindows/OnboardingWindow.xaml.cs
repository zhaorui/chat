using System;
using System.Threading.Tasks;
using System.Windows;

namespace SecureDeviceChat
{
    public partial class OnboardingWindow : Window
    {
        private int _currentStep = 0;
        private bool _isProcessing = false;
        private bool _isServerReachable = false;

        public OnboardingWindow()
        {
            InitializeComponent();
            LoadServerUrl();
            ShowStep(0);
        }

        private void LoadServerUrl()
        {
            var savedUrl = AppSettings.Default.ServerUrl;
            if (!string.IsNullOrEmpty(savedUrl))
            {
                ServerUrlTextBox.Text = savedUrl;
            }
        }

        private void ShowStep(int step)
        {
            _currentStep = step;

            Step1Panel.Visibility = step == 0 ? Visibility.Visible : Visibility.Collapsed;
            Step2Panel.Visibility = step == 1 ? Visibility.Visible : Visibility.Collapsed;
            Step3Panel.Visibility = step == 2 ? Visibility.Visible : Visibility.Collapsed;

            BackButton.Visibility = step > 0 ? Visibility.Visible : Visibility.Collapsed;

            if (step == 0)
            {
                // Reset button text for step 0
                GenerateButtonText.Text = "Generate Identity";
                GenerateButton.IsEnabled = true;
            }
            else if (step == 1)
            {
                RegisterButton.IsEnabled = true;
            }
        }

        private async void GenerateIdentity_Click(object sender, RoutedEventArgs e)
        {
            // If certificate already exists, go to next step
            if (CertificateService.Instance.CurrentCertificate != null)
            {
                ShowStep(1);
                return;
            }

            if (_isProcessing) return;

            _isProcessing = true;
            GenerateButton.IsEnabled = false;
            ErrorText.Visibility = Visibility.Collapsed;
            GenerateButtonText.Text = "Generating...";

            try
            {
                var certService = CertificateService.Instance;
                var cert = certService.GenerateCertificate();

                FingerprintText.Text = cert.Fingerprint;
                FingerprintPanel.Visibility = Visibility.Visible;

                // Change button to "Continue"
                GenerateButtonText.Text = "Continue";

                await Task.Delay(500);
            }
            catch (Exception ex)
            {
                ErrorText.Text = $"Failed to generate certificate: {ex.Message}";
                ErrorText.Visibility = Visibility.Visible;
            }

            _isProcessing = false;
            GenerateButton.IsEnabled = true;
        }

        private async void CheckServer_Click(object sender, RoutedEventArgs e)
        {
            var serverUrl = ServerUrlTextBox.Text.Trim();
            if (string.IsNullOrEmpty(serverUrl)) return;

            // Save server URL
            AppSettings.Default.ServerUrl = serverUrl;
            AppSettings.Default.Save();

            ServerStatusText.Text = "Checking...";
            ServerStatusText.Foreground = new System.Windows.Media.SolidColorBrush(
                System.Windows.Media.Color.FromRgb(142, 142, 147));

            try
            {
                var isReachable = await NetworkService.Instance.CheckServerHealthAsync(serverUrl);
                _isServerReachable = isReachable;

                if (isReachable)
                {
                    ServerStatusText.Text = "Server reachable";
                    ServerStatusText.Foreground = new System.Windows.Media.SolidColorBrush(
                        System.Windows.Media.Color.FromRgb(52, 199, 89));
                }
                else
                {
                    ServerStatusText.Text = "Cannot reach server";
                    ServerStatusText.Foreground = new System.Windows.Media.SolidColorBrush(
                        System.Windows.Media.Color.FromRgb(255, 59, 48));
                }
            }
            catch
            {
                ServerStatusText.Text = "Cannot reach server";
                ServerStatusText.Foreground = new System.Windows.Media.SolidColorBrush(
                    System.Windows.Media.Color.FromRgb(255, 59, 48));
                _isServerReachable = false;
            }
        }

        private async void Register_Click(object sender, RoutedEventArgs e)
        {
            if (_isProcessing) return;

            _isProcessing = true;
            RegisterButton.IsEnabled = false;
            ErrorText2.Visibility = Visibility.Collapsed;
            RegisterButtonText.Text = "Registering...";

            try
            {
                // Save server URL first
                var serverUrl = ServerUrlTextBox.Text.Trim();
                AppSettings.Default.ServerUrl = serverUrl;
                AppSettings.Default.Save();

                var certService = CertificateService.Instance;
                var fingerprint = certService.CurrentFingerprint;
                var certificate = certService.GetCertificateForTransfer();

                if (fingerprint == null || certificate == null)
                {
                    throw new Exception("No certificate available");
                }

                var response = await NetworkService.Instance.RegisterDeviceAsync(
                    fingerprint,
                    Environment.MachineName,
                    certificate
                );

                if (!string.IsNullOrEmpty(response.id))
                {
                    AppSettings.Default.DeviceId = response.id;
                    AppSettings.Default.Save();

                    ShowStep(2);
                }
                else
                {
                    ErrorText2.Text = "Registration failed";
                    ErrorText2.Visibility = Visibility.Visible;
                }
            }
            catch (Exception ex)
            {
                ErrorText2.Text = $"Registration failed: {ex.Message}";
                ErrorText2.Visibility = Visibility.Visible;
            }

            _isProcessing = false;
            RegisterButton.IsEnabled = true;
            RegisterButtonText.Text = "Register";
        }

        private void Skip_Click(object sender, RoutedEventArgs e)
        {
            // Save server URL even if skipping
            var serverUrl = ServerUrlTextBox.Text.Trim();
            if (!string.IsNullOrEmpty(serverUrl))
            {
                AppSettings.Default.ServerUrl = serverUrl;
                AppSettings.Default.Save();
            }

            ShowStep(2);
        }

        private void Back_Click(object sender, RoutedEventArgs e)
        {
            ShowStep(_currentStep - 1);
        }

        private void Next_Click(object sender, RoutedEventArgs e)
        {
            // This button is now removed, logic moved to GenerateIdentity_Click
        }

        private void Complete_Click(object sender, RoutedEventArgs e)
        {
            DialogResult = true;
            Close();
        }
    }
}
