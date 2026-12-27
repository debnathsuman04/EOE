using UnityEngine;

namespace SuPraStudio.EchoesOfEarth.Core
{
    public enum MusicMood
    {
        Silence,
        AmbientOnly,
        Exploration,
        Tension,
        Discovery,
        Climax
    }

    /// <summary>
    /// Multi-stem adaptive BGM controller with intentional silence support
    /// and independent volume controls per Section 6 of the Master Brief.
    /// </summary>
    public class AdaptiveMusicController : MonoBehaviour
    {
        [Header("Synchronized BGM Stems")]
        public AudioSource AmbientStem;
        public AudioSource ExplorationStem;
        public AudioSource TensionStem;
        public AudioSource DiscoveryStem;

        [Header("Mix Controls (0.0 - 1.0)")]
        [Range(0f, 1f)] public float MasterVolume = 1.0f;
        [Range(0f, 1f)] public float MusicVolume = 0.85f;
        [Range(0f, 1f)] public float AmbientVolume = 0.80f;
        [Range(0f, 1f)] public float SfxVolume = 0.90f;
        [Range(0f, 1f)] public float DialogueVolume = 1.0f;

        [Header("Transition")]
        public float CrossfadeSpeed = 1.4f;
        public MusicMood ActiveMood = MusicMood.AmbientOnly;

        private float _targetAmbient;
        private float _targetExploration;
        private float _targetTension;
        private float _targetDiscovery;

        private void Start()
        {
            SetMood(ActiveMood);
        }

        public void SetMood(MusicMood mood)
        {
            ActiveMood = mood;
            switch (mood)
            {
                case MusicMood.Silence:
                    _targetAmbient = 0f; _targetExploration = 0f; _targetTension = 0f; _targetDiscovery = 0f;
                    break;
                case MusicMood.AmbientOnly:
                    _targetAmbient = 1f; _targetExploration = 0f; _targetTension = 0f; _targetDiscovery = 0f;
                    break;
                case MusicMood.Exploration:
                    _targetAmbient = 0.7f; _targetExploration = 1f; _targetTension = 0f; _targetDiscovery = 0f;
                    break;
                case MusicMood.Tension:
                    _targetAmbient = 0.8f; _targetExploration = 0.15f; _targetTension = 1f; _targetDiscovery = 0f;
                    break;
                case MusicMood.Discovery:
                    _targetAmbient = 0.5f; _targetExploration = 0.6f; _targetTension = 0f; _targetDiscovery = 1f;
                    break;
                case MusicMood.Climax:
                    _targetAmbient = 0.6f; _targetExploration = 0.4f; _targetTension = 1f; _targetDiscovery = 0.85f;
                    break;
            }
        }

        private void Update()
        {
            float step = CrossfadeSpeed * Time.unscaledDeltaTime;
            FadeStem(AmbientStem, _targetAmbient * AmbientVolume * MasterVolume, step);
            FadeStem(ExplorationStem, _targetExploration * MusicVolume * MasterVolume, step);
            FadeStem(TensionStem, _targetTension * MusicVolume * MasterVolume, step);
            FadeStem(DiscoveryStem, _targetDiscovery * MusicVolume * MasterVolume, step);
        }

        private static void FadeStem(AudioSource source, float targetVol, float step)
        {
            if (source == null) return;
            source.volume = Mathf.MoveTowards(source.volume, Mathf.Clamp01(targetVol), step);
        }
    }
}
