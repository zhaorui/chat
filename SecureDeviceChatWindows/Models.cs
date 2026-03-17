using System;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Text;

namespace SecureDeviceChat
{
    // Device model
    public class Device
    {
        public string Id { get; set; } = "";
        public string Fingerprint { get; set; } = "";
        public string Name { get; set; } = "";
        public byte[]? Certificate { get; set; }
        public DateTime RegisteredAt { get; set; }
        public DateTime LastSeen { get; set; }
        public bool IsOnline { get; set; }
        public bool IsTrusted { get; set; }

        public string FingerprintShort => Fingerprint.Length > 8 ? Fingerprint.Substring(0, 8) + "..." : Fingerprint;
    }

    // Message model
    public class Message
    {
        public string Id { get; set; } = Guid.NewGuid().ToString();
        public string SenderFingerprint { get; set; } = "";
        public string ReceiverFingerprint { get; set; } = "";
        public string Content { get; set; } = "";
        public DateTime Timestamp { get; set; } = DateTime.Now;
        public MessageStatus Status { get; set; } = MessageStatus.Sending;

        public bool IsFromCurrentDevice(string currentFingerprint)
        {
            return SenderFingerprint == currentFingerprint;
        }

        public string FormattedTime => Timestamp.ToString("HH:mm");
    }

    public enum MessageStatus
    {
        Sending,
        Sent,
        Delivered,
        Failed
    }

    // API Request/Response models
    public class DeviceRegistrationRequest
    {
        public string fingerprint { get; set; } = "";
        public string name { get; set; } = "";
        public string certificate { get; set; } = "";
    }

    public class DeviceRegistrationResponse
    {
        public string id { get; set; } = "";
        public bool success { get; set; }
        public string? message { get; set; }
    }

    public class DeviceListResponse
    {
        public List<DeviceDto> devices { get; set; } = new();
    }

    public class DeviceDto
    {
        public string id { get; set; } = "";
        public string fingerprint { get; set; } = "";
        public string name { get; set; } = "";
        public string lastSeen { get; set; } = "";
        public string? certificate { get; set; }
    }

    public class CertificateResponse
    {
        public string certificate { get; set; } = "";
    }

    public class HealthResponse
    {
        public string status { get; set; } = "";
    }

    // WebSocket message
    public class WebSocketMessage
    {
        public string type { get; set; } = "";
        public string? from { get; set; }
        public string? to { get; set; }
        public string? content { get; set; }
        public long timestamp { get; set; }
        public string? message { get; set; }  // For device_deleted messages
    }
}
