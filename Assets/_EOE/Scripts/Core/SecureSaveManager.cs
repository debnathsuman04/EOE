using System;
using System.IO;
using UnityEngine;

namespace SuPraStudio.EchoesOfEarth.Core
{
    [Serializable]
    public class SavePayload
    {
        public int SchemaVersion = 1;
        public int Chapter = 1;
        public int Level = 1;
        public string CheckpointId = "L1_START";
        public string SavedUtcIso;
    }

    /// <summary>
    /// Bridges Unity C# to the native Android Keystore AES-GCM plugin (EoESecureVault.kt).
    /// </summary>
    public class SecureSaveManager : MonoBehaviour
    {
        private const string VaultClassName = "com.suprastudio.echoesofearth.security.EoESecureVault";

        public bool SaveCheckpoint(string slotName, SavePayload payload)
        {
            payload.SavedUtcIso = DateTime.UtcNow.ToString("o");
            string json = JsonUtility.ToJson(payload);

#if UNITY_ANDROID && !UNITY_EDITOR
            try
            {
                using var unityPlayer = new AndroidJavaClass("com.unity3d.player.UnityPlayer");
                using var activity = unityPlayer.GetStatic<AndroidJavaObject>("currentActivity");
                using var vault = new AndroidJavaClass(VaultClassName);
                return vault.CallStatic<bool>("writeEncryptedSave", activity, slotName, json);
            }
            catch (Exception ex)
            {
                Debug.LogError($"[EOE Security] Android Keystore save failed: {ex.Message}");
                return false;
            }
#else
            // Desktop Editor fallback ONLY (unencrypted local test file; never shipped on Android)
            string path = Path.Combine(Application.persistentDataPath, $"{slotName}_editor.json");
            File.WriteAllText(path, json);
            return true;
#endif
        }

        public SavePayload LoadCheckpoint(string slotName)
        {
            string json = "";
#if UNITY_ANDROID && !UNITY_EDITOR
            try
            {
                using var unityPlayer = new AndroidJavaClass("com.unity3d.player.UnityPlayer");
                using var activity = unityPlayer.GetStatic<AndroidJavaObject>("currentActivity");
                using var vault = new AndroidJavaClass(VaultClassName);
                json = vault.CallStatic<string>("readEncryptedSave", activity, slotName);
            }
            catch (Exception ex)
            {
                Debug.LogError($"[EOE Security] Android Keystore load failed: {ex.Message}");
                return null;
            }
#else
            string path = Path.Combine(Application.persistentDataPath, $"{slotName}_editor.json");
            if (File.Exists(path))
            {
                json = File.ReadAllText(path);
            }
#endif
            if (string.IsNullOrWhiteSpace(json)) return null;
            return JsonUtility.FromJson<SavePayload>(json);
        }
    }
}
