using System;
using System.Windows;

namespace SecureDeviceChat
{
    public partial class DeviceDetailWindow : Window
    {
        private readonly Device _device;

        public DeviceDetailWindow(Device device)
        {
            InitializeComponent();
            _device = device;

            LoadDeviceInfo();
        }

        private void LoadDeviceInfo()
        {
            DeviceNameText.Text = _device.Name;
            FingerprintText.Text = _device.Fingerprint;
            RegisteredText.Text = _device.RegisteredAt.ToString("yyyy-MM-dd HH:mm");
            LastSeenText.Text = GetRelativeTime(_device.LastSeen);

            // Check if device is trusted
            var trustedDevices = AppSettings.Default.TrustedDevices;
            var isTrusted = trustedDevices.Contains(_device.Fingerprint);
            ActionsPanel.Visibility = isTrusted ? Visibility.Visible : Visibility.Collapsed;

            // Get connection status
            var status = MessagingService.Instance.GetConnectionStatus(_device.Fingerprint);
            StatusText.Text = status switch
            {
                ConnectionStatus.Connected => "Connected",
                ConnectionStatus.Connecting => "Connecting...",
                _ => "Disconnected"
            };

            StatusIndicator.Fill = status switch
            {
                ConnectionStatus.Connected => new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(52, 199, 89)),
                ConnectionStatus.Connecting => new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(255, 149, 0)),
                _ => new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(142, 142, 147))
            };
        }

        private string GetRelativeTime(DateTime dateTime)
        {
            var span = DateTime.Now - dateTime;
            if (span.TotalMinutes < 1) return "Just now";
            if (span.TotalMinutes < 60) return $"{(int)span.TotalMinutes} minutes ago";
            if (span.TotalHours < 24) return $"{(int)span.TotalHours} hours ago";
            if (span.TotalDays < 7) return $"{(int)span.TotalDays} days ago";
            return dateTime.ToString("yyyy-MM-dd HH:mm");
        }

        private void Done_Click(object sender, RoutedEventArgs e)
        {
            Close();
        }

        private void RemoveTrust_Click(object sender, RoutedEventArgs e)
        {
            var result = MessageBox.Show(
                "Are you sure you want to remove trust for this device? You will need to trust it again to communicate.",
                "Remove Trust",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning);

            if (result == MessageBoxResult.Yes)
            {
                var trustedDevices = AppSettings.Default.TrustedDevices;
                trustedDevices.Remove(_device.Fingerprint);
                AppSettings.Default.TrustedDevices = trustedDevices;
                AppSettings.Default.Save();
                Close();
            }
        }
    }
}
