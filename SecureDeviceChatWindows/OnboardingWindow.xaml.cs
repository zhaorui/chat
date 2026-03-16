using System;
using System.Threading.Tasks;
using System.Windows;

namespace SecureDeviceChat
{
    public partial class OnboardingWindow : Window
    {
        private int _currentStep = 0;
        private bool _isProcessing = false;

        public OnboardingWindow()
        {
            InitializeComponent();
            ShowStep(0);
        }

        private void ShowStep(int step)
        {
            _currentStep = step;

            Step1Panel.Visibility = step == 0 ? Visibility.Visible : Visibility.Collapsed;
            Step2Panel.Visibility = step == 1 ? Visibility.Visible : Visibility.Collapsed;
            Step3Panel.Visibility = step == 2 ? Visibility.Visible : Visibility.Collapsed;

            BackButton.Visibility = step > 0 ? Visibility.Visible : Visibility.Collapsed;
            NextButton.Visibility = step < 2 ? Visibility.Visible : Visibility.Collapsed;

            if (step == 0)
            {
                NextButton.Content = "Continue";
                GenerateButton.IsEnabled = true;
            }
            else if (step == 1)
            {
                NextButton.Content = "Continue";
                RegisterButton.IsEnabled = true;
            }
        }

        private async void GenerateIdentity_Click(object sender, RoutedEventArgs e)
        {
            if (_isProcessing) return;

            _isProcessing = true;
            GenerateButton.IsEnabled = false;
            ErrorText.Visibility = Visibility.Collapsed;

            try
            {
                var certService = CertificateService.Instance;
                var cert = certService.GenerateCertificate();

                FingerprintText.Text = cert.Fingerprint;
                FingerprintPanel.Visibility = Visibility.Visible;
                NextButton.IsEnabled = true;

                await Task.Delay(500);
                ShowStep(1);
            }
            catch (Exception ex)
            {
                ErrorText.Text = $"Failed to generate certificate: {ex.Message}";
                ErrorText.Visibility = Visibility.Visible;
            }

            _isProcessing = false;
            GenerateButton.IsEnabled = true;
        }

        private async void Register_Click(object sender, RoutedEventArgs e)
        {
            if (_isProcessing) return;

            _isProcessing = true;
            RegisterButton.IsEnabled = false;
            ErrorText2.Visibility = Visibility.Collapsed;

            try
            {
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
        }

        private void Skip_Click(object sender, RoutedEventArgs e)
        {
            ShowStep(2);
        }

        private void Back_Click(object sender, RoutedEventArgs e)
        {
            ShowStep(_currentStep - 1);
        }

        private void Next_Click(object sender, RoutedEventArgs e)
        {
            if (_currentStep == 0 && CertificateService.Instance.CurrentCertificate == null)
            {
                ErrorText.Text = "Please generate a certificate first";
                ErrorText.Visibility = Visibility.Visible;
                return;
            }

            ShowStep(_currentStep + 1);
        }

        private void Complete_Click(object sender, RoutedEventArgs e)
        {
            DialogResult = true;
            Close();
        }
    }
}
