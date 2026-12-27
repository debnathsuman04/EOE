using UnityEngine;
using UnityEngine.Events;

namespace SuPraStudio.EchoesOfEarth.Core
{
    /// <summary>
    /// Represents any photorealistic real-world object or scientific instrument
    /// that players can tap, hold, or inspect in 3D via touchscreen.
    /// </summary>
    public class InteractiveObject : MonoBehaviour
    {
        [Header("Object Identity")]
        public string ObjectId;
        public string DisplayName;
        [TextArea] public string InspectionNote;
        public bool RequiresHold = false;
        public bool Supports3DRotationInspect = true;

        [Header("Optional Journal Unlock")]
        public bool UnlocksJournalOnInspect = false;
        public JournalEntry LinkedJournalEntry;

        [Header("Events")]
        public UnityEvent OnTapInteract;
        public UnityEvent OnHoldInteract;

        private bool _inspected;

        public void Interact(bool isHold)
        {
            if (RequiresHold && !isHold) return;

            if (isHold)
            {
                OnHoldInteract?.Invoke();
            }
            else
            {
                OnTapInteract?.Invoke();
            }

            if (!_inspected)
            {
                _inspected = true;
                if (UnlocksJournalOnInspect && GameStateManager.Instance != null)
                {
                    GameStateManager.Instance.UnlockJournalEntry(LinkedJournalEntry);
                }
            }
        }
    }
}
