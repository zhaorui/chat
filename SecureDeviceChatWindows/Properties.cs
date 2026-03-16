using System.Configuration;

namespace SecureDeviceChat
{
    internal sealed class AppSettings : ApplicationSettingsBase
    {
        private static readonly AppSettings _default = (AppSettings)Synchronized(new AppSettings());

        public static AppSettings Default => _default;

        [UserScopedSetting]
        [DefaultSettingValue("http://localhost:8080")]
        public string ServerUrl
        {
            get => (string)this[nameof(ServerUrl)];
            set => this[nameof(ServerUrl)] = value;
        }

        [UserScopedSetting]
        [DefaultSettingValue("")]
        public string DeviceId
        {
            get => (string)this[nameof(DeviceId)];
            set => this[nameof(DeviceId)] = value;
        }

        [UserScopedSetting]
        [DefaultSettingValue("False")]
        public bool IsOnboardingComplete
        {
            get => (bool)this[nameof(IsOnboardingComplete)];
            set => this[nameof(IsOnboardingComplete)] = value;
        }
    }
}
