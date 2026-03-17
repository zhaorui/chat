using System;
using System.Collections.Generic;
using System.Net.Http;
using System.Threading.Tasks;
using Newtonsoft.Json;

namespace SecureDeviceChat
{
    public class NetworkService
    {
        private static NetworkService? _instance;
        public static NetworkService Instance => _instance ??= new NetworkService();

        private readonly HttpClient _httpClient;
        private string _serverUrl;

        public string ServerUrl
        {
            get => _serverUrl;
            set
            {
                _serverUrl = value;
                AppSettings.Default.ServerUrl = value;
                AppSettings.Default.Save();
            }
        }

        private NetworkService()
        {
            _httpClient = new HttpClient
            {
                Timeout = TimeSpan.FromSeconds(30)
            };

            _serverUrl = AppSettings.Default.ServerUrl;
            if (string.IsNullOrEmpty(_serverUrl))
            {
                _serverUrl = "http://localhost:8080";
            }
        }

        // Device Registration
        public async Task<DeviceRegistrationResponse> RegisterDeviceAsync(string fingerprint, string name, string certificate)
        {
            var url = $"{_serverUrl}/api/devices/register";
            var request = new DeviceRegistrationRequest
            {
                fingerprint = fingerprint,
                name = name,
                certificate = certificate
            };

            var json = JsonConvert.SerializeObject(request);
            var content = new StringContent(json, System.Text.Encoding.UTF8, "application/json");

            var response = await _httpClient.PostAsync(url, content);
            var responseJson = await response.Content.ReadAsStringAsync();

            return JsonConvert.DeserializeObject<DeviceRegistrationResponse>(responseJson)
                ?? new DeviceRegistrationResponse();
        }

        // Get Device List
        public async Task<List<Device>> FetchDevicesAsync()
        {
            var url = $"{_serverUrl}/api/devices";
            var response = await _httpClient.GetAsync(url);
            var json = await response.Content.ReadAsStringAsync();

            var listResponse = JsonConvert.DeserializeObject<DeviceListResponse>(json);
            var devices = new List<Device>();

            if (listResponse?.devices != null)
            {
                foreach (var dto in listResponse.devices)
                {
                    devices.Add(new Device
                    {
                        Id = dto.id,
                        Fingerprint = dto.fingerprint,
                        Name = dto.name,
                        LastSeen = DateTime.TryParse(dto.lastSeen, out var dt) ? dt : DateTime.Now,
                        Certificate = !string.IsNullOrEmpty(dto.certificate)
                            ? Convert.FromBase64String(dto.certificate)
                            : null
                    });
                }
            }

            return devices;
        }

        // Get Device Certificate
        public async Task<byte[]> FetchDeviceCertificateAsync(string deviceId)
        {
            var url = $"{_serverUrl}/api/devices/{deviceId}/certificate";
            var response = await _httpClient.GetAsync(url);
            var json = await response.Content.ReadAsStringAsync();

            var certResponse = JsonConvert.DeserializeObject<CertificateResponse>(json);
            if (certResponse != null && !string.IsNullOrEmpty(certResponse.certificate))
            {
                return Convert.FromBase64String(certResponse.certificate);
            }

            throw new Exception("Certificate not available");
        }

        // Health Check
        public async Task<bool> CheckServerConnectionAsync()
        {
            try
            {
                var url = $"{_serverUrl}/api/health";
                var response = await _httpClient.GetAsync(url);
                return response.StatusCode == System.Net.HttpStatusCode.OK;
            }
            catch
            {
                return false;
            }
        }

        // Health Check with custom URL
        public async Task<bool> CheckServerHealthAsync(string serverUrl)
        {
            try
            {
                var url = $"{serverUrl}/api/health";
                var response = await _httpClient.GetAsync(url);
                return response.StatusCode == System.Net.HttpStatusCode.OK;
            }
            catch
            {
                return false;
            }
        }

        // Get Device by Fingerprint
        public async Task<Device?> GetDeviceByFingerprintAsync(string fingerprint)
        {
            try
            {
                var url = $"{_serverUrl}/api/devices/by-fingerprint/{fingerprint}";
                var response = await _httpClient.GetAsync(url);
                var json = await response.Content.ReadAsStringAsync();

                var dto = JsonConvert.DeserializeObject<DeviceDto>(json);
                if (dto != null)
                {
                    return new Device
                    {
                        Id = dto.id,
                        Fingerprint = dto.fingerprint,
                        Name = dto.name,
                        LastSeen = DateTime.TryParse(dto.lastSeen, out var dt) ? dt : DateTime.Now
                    };
                }
            }
            catch { }

            return null;
        }
    }
}
