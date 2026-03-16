using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace SecureDeviceChat
{
    public class CertificateService
    {
        private static CertificateService? _instance;
        public static CertificateService Instance => _instance ??= new CertificateService();

        private Certificate? _currentCertificate;
        private string? _currentFingerprint;

        public Certificate? CurrentCertificate => _currentCertificate;
        public string? CurrentFingerprint => _currentFingerprint;
        public bool IsCertificateAvailable => _currentCertificate != null;

        private readonly string _certFilePath;
        private readonly string _keyFilePath;

        private CertificateService()
        {
            var appDataPath = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "SecureDeviceChat");
            Directory.CreateDirectory(appDataPath);

            _certFilePath = Path.Combine(appDataPath, "certificate.dat");
            _keyFilePath = Path.Combine(appDataPath, "privatekey.dat");

            LoadExistingCertificate();
        }

        private void LoadExistingCertificate()
        {
            try
            {
                if (File.Exists(_certFilePath) && File.Exists(_keyFilePath))
                {
                    var certData = File.ReadAllBytes(_certFilePath);
                    var keyData = File.ReadAllBytes(_keyFilePath);

                    _currentFingerprint = GenerateFingerprint(certData);

                    _currentCertificate = new Certificate
                    {
                        Data = certData,
                        Fingerprint = _currentFingerprint,
                        PrivateKey = keyData,
                        CommonName = Environment.MachineName,
                        ValidFrom = DateTime.Now,
                        ValidTo = DateTime.Now.AddYears(1)
                    };
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"Failed to load certificate: {ex.Message}");
            }
        }

        public Certificate GenerateCertificate()
        {
            // Generate RSA key pair
            using var rsa = RSA.Create(2048);

            var publicKeyData = rsa.ExportRSAPublicKey();
            var privateKeyData = rsa.ExportRSAPrivateKey();

            // Create certificate data (simplified)
            var certData = CreateCertificateData(publicKeyData);

            // Calculate fingerprint
            _currentFingerprint = GenerateFingerprint(certData);

            // Save to files
            File.WriteAllBytes(_certFilePath, certData);
            File.WriteAllBytes(_keyFilePath, privateKeyData);

            _currentCertificate = new Certificate
            {
                Data = certData,
                Fingerprint = _currentFingerprint,
                PrivateKey = privateKeyData,
                CommonName = Environment.MachineName,
                ValidFrom = DateTime.Now,
                ValidTo = DateTime.Now.AddYears(1)
            };

            return _currentCertificate;
        }

        private byte[] CreateCertificateData(byte[] publicKeyData)
        {
            using var ms = new MemoryStream();

            // Version (2)
            ms.WriteByte(2);

            // Serial number
            var serial = BitConverter.GetBytes(DateTime.Now.Ticks);
            ms.Write(serial);

            // Common name
            var nameBytes = Encoding.UTF8.GetBytes(Environment.MachineName);
            var nameLength = BitConverter.GetBytes((short)nameBytes.Length);
            ms.Write(nameLength);
            ms.Write(nameBytes);

            // Public key
            var keyLength = BitConverter.GetBytes((short)publicKeyData.Length);
            ms.Write(keyLength);
            ms.Write(publicKeyData);

            // Timestamp
            var timestamp = BitConverter.GetBytes(DateTime.Now.Ticks);
            ms.Write(timestamp);

            return ms.ToArray();
        }

        public static string GenerateFingerprint(byte[] certData)
        {
            using var sha256 = SHA256.Create();
            var hash = sha256.ComputeHash(certData);
            return BitConverter.ToString(hash).Replace("-", "").ToLower();
        }

        public string? GetCertificateForTransfer()
        {
            return _currentCertificate?.Data != null
                ? Convert.ToBase64String(_currentCertificate.Data)
                : null;
        }

        public void DeleteCertificate()
        {
            if (File.Exists(_certFilePath))
                File.Delete(_certFilePath);
            if (File.Exists(_keyFilePath))
                File.Delete(_keyFilePath);

            _currentCertificate = null;
            _currentFingerprint = null;
        }
    }

    public class Certificate
    {
        public byte[] Data { get; set; } = Array.Empty<byte>();
        public string Fingerprint { get; set; } = "";
        public byte[] PrivateKey { get; set; } = Array.Empty<byte>();
        public string CommonName { get; set; } = "";
        public DateTime ValidFrom { get; set; }
        public DateTime ValidTo { get; set; }

        public bool IsValid => DateTime.Now >= ValidFrom && DateTime.Now <= ValidTo;
        public bool IsExpired => DateTime.Now > ValidTo;

        public string Base64Encoded => Convert.ToBase64String(Data);
    }
}
