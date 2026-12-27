using System;
using System.Collections.Generic;
using UnityEngine;

namespace SuPraStudio.EchoesOfEarth.Core
{
    public enum CuriosityPhase
    {
        Discover,
        Investigate,
        Understand,
        Overcome,
        Reveal
    }

    [Serializable]
    public class JournalEntry
    {
        public string Id;
        public string Title;
        public string Summary;
        public bool IsVerifiedScience; // true = Real Science, false = In-World Anomaly Note
    }

    /// <summary>
    /// Central campaign state & curiosity-loop coordinator for ECHOES OF EARTH.
    /// </summary>
    public class GameStateManager : MonoBehaviour
    {
        public static GameStateManager Instance { get; private set; }

        [Header("Campaign Progression")]
        [Range(1, 4)] public int CurrentChapter = 1;
        [Range(1, 12)] public int CurrentLevel = 1;
        public CuriosityPhase CurrentPhase = CuriosityPhase.Discover;

        public event Action<CuriosityPhase> OnCuriosityPhaseChanged;
        public event Action<JournalEntry> OnJournalUnlocked;
        public event Action<int> OnLevelCompleted;

        private readonly Dictionary<string, JournalEntry> _journal = new Dictionary<string, JournalEntry>();
        private readonly HashSet<int> _completedLevels = new HashSet<int>();

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        public void SetCuriosityPhase(CuriosityPhase nextPhase)
        {
            if (CurrentPhase == nextPhase) return;
            CurrentPhase = nextPhase;
            OnCuriosityPhaseChanged?.Invoke(nextPhase);
        }

        public bool UnlockJournalEntry(JournalEntry entry)
        {
            if (entry == null || string.IsNullOrWhiteSpace(entry.Id)) return false;
            if (_journal.ContainsKey(entry.Id)) return false;

            _journal[entry.Id] = entry;
            OnJournalUnlocked?.Invoke(entry);
            return true;
        }

        public void CompleteCurrentLevel()
        {
            _completedLevels.Add(CurrentLevel);
            SetCuriosityPhase(CuriosityPhase.Reveal);
            OnLevelCompleted?.Invoke(CurrentLevel);
        }

        public IReadOnlyCollection<JournalEntry> GetJournalEntries() => _journal.Values;
        public IReadOnlyCollection<int> GetCompletedLevels() => _completedLevels;
    }
}
