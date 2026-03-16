using System;
using System.Collections.Generic;
using System.Net.WebSockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Newtonsoft.Json;

namespace SecureDeviceChat
{
    public class MessagingService
    {
        private static MessagingService? _instance;
        public static MessagingService Instance => _instance ??= new MessagingService();

        private readonly Dictionary<string, ClientWebSocket> _sockets = new();
        private readonly Dictionary<string, Action<Message>> _listeners = new();
        private readonly Dictionary<string, CancellationTokenSource> _cancellationTokens = new();
        private string _serverUrl;
        private ClientWebSocket? _selfSocket;
        private CancellationTokenSource? _selfCancellationToken;
        private string? _deviceId;

        public event Action<string, ConnectionStatus>? ConnectionStatusChanged;
        public event Action<Message>? MessageReceived;
        public event Action? DeviceDeleted;

        public bool IsOnline { get; private set; }

        private MessagingService()
        {
            _serverUrl = AppSettings.Default.ServerUrl;
            if (string.IsNullOrEmpty(_serverUrl))
            {
                _serverUrl = "http://localhost:8080";
            }
            _deviceId = AppSettings.Default.DeviceId;
        }

        public void SetServerUrl(string url)
        {
            _serverUrl = url;
        }

        /// Connect to server to show device as online
        public async void ConnectToServerAsSelf()
        {
            if (string.IsNullOrEmpty(_deviceId))
            {
                Console.WriteLine("No device ID available for self-connection");
                return;
            }

            // Already connected
            if (_selfSocket != null && IsOnline)
            {
                return;
            }

            var wsUrl = _serverUrl.Replace("http://", "ws://") + $"/ws/connect/{_deviceId}";
            _selfSocket = new ClientWebSocket();
            _selfCancellationToken = new CancellationTokenSource();

            Console.WriteLine("Connecting to server as self for online status...");

            try
            {
                await _selfSocket.ConnectAsync(new Uri(wsUrl), _selfCancellationToken.Token);

                if (_selfSocket.State == WebSocketState.Open)
                {
                    IsOnline = true;
                    Console.WriteLine("Self WebSocket connected - device is online");

                    // Start receiving messages
                    _ = ReceiveSelfMessagesAsync(_selfSocket, _selfCancellationToken.Token);
                }
            }
            catch (Exception ex)
            {
                IsOnline = false;
                Console.WriteLine($"Self WebSocket connection error: {ex.Message}");
            }
        }

        private async Task ReceiveSelfMessagesAsync(ClientWebSocket ws, CancellationToken ct)
        {
            var buffer = new byte[4096];
            var messageBuffer = new List<byte>();

            try
            {
                while (ws.State == WebSocketState.Open && !ct.IsCancellationRequested)
                {
                    var result = await ws.ReceiveAsync(new ArraySegment<byte>(buffer), ct);

                    if (result.MessageType == WebSocketMessageType.Close)
                    {
                        break;
                    }

                    messageBuffer.AddRange(buffer.AsSpan(0, result.Count).ToArray());

                    if (result.EndOfMessage)
                    {
                        var text = Encoding.UTF8.GetString(messageBuffer.ToArray());
                        HandleSelfMessage(text);
                        messageBuffer.Clear();
                    }
                }
            }
            catch (OperationCanceledException) { }
            catch (Exception ex)
            {
                Console.WriteLine($"Self receive error: {ex.Message}");
            }
            finally
            {
                IsOnline = false;
                Console.WriteLine("Self WebSocket disconnected");
            }
        }

        private void HandleSelfMessage(string text)
        {
            try
            {
                var wsMsg = JsonConvert.DeserializeObject<WebSocketMessage>(text);
                if (wsMsg == null) return;

                switch (wsMsg.type)
                {
                    case "device_deleted":
                        Console.WriteLine($"Device deleted from server: {wsMsg.message}");
                        System.Windows.Application.Current?.Dispatcher.Invoke(() =>
                        {
                            DeviceDeleted?.Invoke();
                        });
                        break;
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"Error handling self message: {ex.Message}");
            }
        }

        /// Disconnect from server
        public void DisconnectFromServer()
        {
            if (_selfCancellationToken != null)
            {
                _selfCancellationToken.Cancel();
                _selfCancellationToken = null;
            }

            if (_selfSocket != null && _selfSocket.State == WebSocketState.Open)
            {
                try
                {
                    _selfSocket.CloseAsync(WebSocketCloseStatus.NormalClosure, "", CancellationToken.None).Wait(1000);
                }
                catch { }
                _selfSocket = null;
            }

            IsOnline = false;
        }

        public void SetDeviceId(string deviceId)
        {
            _deviceId = deviceId;
            AppSettings.Default.DeviceId = deviceId;
            AppSettings.Default.Save();
        }

        public async void Connect(Device device, Action<Message> onMessage)
        {
            if (_sockets.ContainsKey(device.Fingerprint))
            {
                return; // Already connected
            }

            _listeners[device.Fingerprint] = onMessage;

            var wsUrl = _serverUrl.Replace("http://", "ws://") + $"/ws/connect/{device.Id}";
            var ws = new ClientWebSocket();
            var cts = new CancellationTokenSource();

            _sockets[device.Fingerprint] = ws;
            _cancellationTokens[device.Fingerprint] = cts;

            ConnectionStatusChanged?.Invoke(device.Fingerprint, ConnectionStatus.Connecting);

            try
            {
                await ws.ConnectAsync(new Uri(wsUrl), cts.Token);

                if (ws.State == WebSocketState.Open)
                {
                    ConnectionStatusChanged?.Invoke(device.Fingerprint, ConnectionStatus.Connected);

                    // Start receiving messages
                    _ = ReceiveMessagesAsync(device.Fingerprint, ws, cts.Token);
                }
            }
            catch (Exception ex)
            {
                ConnectionStatusChanged?.Invoke(device.Fingerprint, ConnectionStatus.Error);
                Console.WriteLine($"WebSocket connection error for {device.Fingerprint}: {ex.Message}");
            }
        }

        private async Task ReceiveMessagesAsync(string fingerprint, ClientWebSocket ws, CancellationToken ct)
        {
            var buffer = new byte[4096];
            var messageBuffer = new List<byte>();

            try
            {
                while (ws.State == WebSocketState.Open && !ct.IsCancellationRequested)
                {
                    var result = await ws.ReceiveAsync(new ArraySegment<byte>(buffer), ct);

                    if (result.MessageType == WebSocketMessageType.Close)
                    {
                        await ws.CloseAsync(WebSocketCloseStatus.NormalClosure, "", CancellationToken.None);
                        break;
                    }

                    messageBuffer.AddRange(buffer.AsSpan(0, result.Count).ToArray());

                    if (result.EndOfMessage)
                    {
                        var text = Encoding.UTF8.GetString(messageBuffer.ToArray());
                        HandleIncomingMessage(text, fingerprint);
                        messageBuffer.Clear();
                    }
                }
            }
            catch (OperationCanceledException)
            {
                // Normal cancellation
            }
            catch (Exception ex)
            {
                Console.WriteLine($"Receive error: {ex.Message}");
            }
            finally
            {
                ConnectionStatusChanged?.Invoke(fingerprint, ConnectionStatus.Disconnected);
                _sockets.Remove(fingerprint);
                _cancellationTokens.Remove(fingerprint);
            }
        }

        public void Disconnect(Device device)
        {
            if (_cancellationTokens.TryGetValue(device.Fingerprint, out var cts))
            {
                cts.Cancel();
                _cancellationTokens.Remove(device.Fingerprint);
            }

            if (_sockets.TryGetValue(device.Fingerprint, out var ws))
            {
                if (ws.State == WebSocketState.Open)
                {
                    try
                    {
                        ws.CloseAsync(WebSocketCloseStatus.NormalClosure, "", CancellationToken.None).Wait(1000);
                    }
                    catch { }
                }
                _sockets.Remove(device.Fingerprint);
            }

            _listeners.Remove(device.Fingerprint);
            ConnectionStatusChanged?.Invoke(device.Fingerprint, ConnectionStatus.Disconnected);
        }

        public void DisconnectAll()
        {
            foreach (var fingerprint in new List<string>(_sockets.Keys))
            {
                if (_cancellationTokens.TryGetValue(fingerprint, out var cts))
                {
                    cts.Cancel();
                }
            }

            _sockets.Clear();
            _cancellationTokens.Clear();
            _listeners.Clear();
        }

        public async Task<Message> SendMessageAsync(Message message, Device device)
        {
            if (!_sockets.TryGetValue(device.Fingerprint, out var ws) || ws.State != WebSocketState.Open)
            {
                throw new Exception("Not connected to device");
            }

            var wsMessage = new WebSocketMessage
            {
                type = "chat",
                from = message.SenderFingerprint,
                to = message.ReceiverFingerprint,
                content = message.Content,
                timestamp = (long)(message.Timestamp - new DateTime(1970, 1, 1)).TotalMilliseconds
            };

            var json = JsonConvert.SerializeObject(wsMessage);
            var bytes = Encoding.UTF8.GetBytes(json);

            await ws.SendAsync(new ArraySegment<byte>(bytes), WebSocketMessageType.Text, true, CancellationToken.None);

            message.Status = MessageStatus.Sent;
            return message;
        }

        public async Task<Message> SendEncryptedMessageAsync(string content, Device device)
        {
            var currentFingerprint = CertificateService.Instance.CurrentFingerprint;
            if (string.IsNullOrEmpty(currentFingerprint))
            {
                throw new Exception("No certificate available");
            }

            var message = new Message
            {
                SenderFingerprint = currentFingerprint,
                ReceiverFingerprint = device.Fingerprint,
                Content = content,
                Status = MessageStatus.Sending
            };

            return await SendMessageAsync(message, device);
        }

        public bool IsConnected(Device device)
        {
            return _sockets.TryGetValue(device.Fingerprint, out var ws) && ws.State == WebSocketState.Open;
        }

        public ConnectionStatus GetConnectionStatus(string fingerprint)
        {
            if (_sockets.TryGetValue(fingerprint, out var ws))
            {
                return ws.State switch
                {
                    WebSocketState.Open => ConnectionStatus.Connected,
                    WebSocketState.Connecting => ConnectionStatus.Connecting,
                    _ => ConnectionStatus.Disconnected
                };
            }
            return ConnectionStatus.Disconnected;
        }

        private void HandleIncomingMessage(string text, string deviceFingerprint)
        {
            try
            {
                var wsMsg = JsonConvert.DeserializeObject<WebSocketMessage>(text);
                if (wsMsg == null) return;

                switch (wsMsg.type)
                {
                    case "chat":
                        var message = new Message
                        {
                            SenderFingerprint = wsMsg.from,
                            ReceiverFingerprint = wsMsg.to,
                            Content = wsMsg.content,
                            Timestamp = new DateTime(1970, 1, 1).AddMilliseconds(wsMsg.timestamp),
                            Status = MessageStatus.Delivered
                        };

                        if (_listeners.TryGetValue(wsMsg.from, out var handler))
                        {
                            System.Windows.Application.Current?.Dispatcher.Invoke(() =>
                            {
                                handler?.Invoke(message);
                            });
                        }
                        else
                        {
                            MessageReceived?.Invoke(message);
                        }
                        break;

                    case "delivered":
                        Console.WriteLine($"Message delivered to: {wsMsg.to}");
                        break;

                    case "error":
                        Console.WriteLine($"Server error: {wsMsg.content}");
                        break;
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"Error handling message: {ex.Message}");
            }
        }
    }

    public enum ConnectionStatus
    {
        Disconnected,
        Connecting,
        Connected,
        Error
    }
}
