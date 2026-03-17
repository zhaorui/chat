using System.Windows;

namespace SecureDeviceChat
{
    public partial class SettingsWindow : Window
    {
        public SettingsWindow()
        {
            InitializeComponent();
            LoadSettings();
        }

        private void LoadSettings()
        {
            var serverUrl = AppSettings.Default.ServerUrl;
            if (string.IsNullOrEmpty(serverUrl))
            {
                serverUrl = "http://localhost:8080";
            }
            ServerUrlTextBox.Text = serverUrl;
            FingerprintText.Text = CertificateService.Instance.CurrentFingerprint ?? "No certificate generated";
            DeviceIdText.Text = AppSettings.Default.DeviceId ?? "Not registered";
        }

        private void Close_Click(object sender, RoutedEventArgs e)
        {
            Close();
        }

        private void ResetDefault_Click(object sender, RoutedEventArgs e)
        {
            ServerUrlTextBox.Text = "http://localhost:8080";
        }

        private void Save_Click(object sender, RoutedEventArgs e)
        {
            var serverUrl = ServerUrlTextBox.Text.Trim();
            if (string.IsNullOrEmpty(serverUrl))
            {
                serverUrl = "http://localhost:8080";
            }

            AppSettings.Default.ServerUrl = serverUrl;
            AppSettings.Default.Save();

            // Update services
            NetworkService.Instance.ServerUrl = serverUrl;
            MessagingService.Instance.SetServerUrl(serverUrl);

            MessageBox.Show("Server URL saved successfully.", "Settings",
                MessageBoxButton.OK, MessageBoxImage.Information);

            Close();
        }
    }
}
