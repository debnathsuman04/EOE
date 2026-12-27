using System;
using UnityEngine;

namespace SuPraStudio.EchoesOfEarth.Core
{
    /// <summary>
    /// 100% Native Android Touchscreen Controller for ECHOES OF EARTH.
    /// Supports virtual joystick, touch camera look, pinch-to-zoom, tap/hold interactions,
    /// customizable sensitivity, one-handed mode, and optional haptic feedback.
    /// </summary>
    public class TouchControlRig : MonoBehaviour
    {
        [Header("Movement & Camera Targets")]
        public CharacterController PlayerController;
        public Transform CameraPivot;
        public Camera PlayerCamera;

        [Header("Player Tuning")]
        public float MoveSpeed = 3.2f;
        public float Gravity = -9.81f;
        [Range(0.05f, 1.5f)] public float CameraSensitivity = 0.25f;
        [Range(0.5f, 2.0f)] public float JoystickSensitivity = 1.0f;
        public float MinPitch = -65f;
        public float MaxPitch = 70f;

        [Header("Pinch-to-Zoom")]
        public float DefaultFov = 60f;
        public float MinFov = 28f;
        public float MaxFov = 65f;
        public float PinchZoomSpeed = 0.08f;

        [Header("Accessibility & Feedback")]
        public bool OneHandedMode = false;
        public bool HapticsEnabled = true;
        public float HoldThresholdSeconds = 0.45f;
        public float InteractionDistance = 3.5f;

        public event Action<InteractiveObject, bool> OnObjectInteracted;

        private int _moveFingerId = -1;
        private int _lookFingerId = -1;
        private Vector2 _moveOrigin;
        private Vector2 _moveDelta;
        private float _yaw;
        private float _pitch;
        private float _verticalVelocity;
        private float _tapStartTime;
        private Vector2 _tapStartPos;
        private bool _holdTriggered;

        private void Start()
        {
            if (PlayerCamera != null)
            {
                PlayerCamera.fieldOfView = DefaultFov;
            }
            if (PlayerController != null)
            {
                _yaw = PlayerController.transform.eulerAngles.y;
            }
        }

        private void Update()
        {
            ProcessTouches();
            ApplyMovement();
            ApplyCameraRotation();
        }

        private void ProcessTouches()
        {
            int count = Input.touchCount;
            if (count == 0)
            {
                _moveFingerId = -1;
                _lookFingerId = -1;
                _moveDelta = Vector2.zero;
                return;
            }

            // Two-finger pinch-to-zoom takes priority when two fingers are active on the look zone
            if (count == 2 && _moveFingerId == -1)
            {
                HandlePinchZoom(Input.GetTouch(0), Input.GetTouch(1));
                return;
            }

            float splitX = OneHandedMode ? Screen.width * 0.35f : Screen.width * 0.45f;

            for (int i = 0; i < count; i++)
            {
                Touch t = Input.GetTouch(i);

                switch (t.phase)
                {
                    case TouchPhase.Began:
                        if (t.position.x < splitX && _moveFingerId == -1)
                        {
                            _moveFingerId = t.fingerId;
                            _moveOrigin = t.position;
                            _moveDelta = Vector2.zero;
                        }
                        else if (_lookFingerId == -1)
                        {
                            _lookFingerId = t.fingerId;
                            _tapStartTime = Time.unscaledTime;
                            _tapStartPos = t.position;
                            _holdTriggered = false;
                        }
                        break;

                    case TouchPhase.Moved:
                        if (t.fingerId == _moveFingerId)
                        {
                            Vector2 raw = (t.position - _moveOrigin) / (Screen.dpi > 0 ? Screen.dpi * 0.55f : 90f);
                            _moveDelta = Vector2.ClampMagnitude(raw * JoystickSensitivity, 1f);
                        }
                        else if (t.fingerId == _lookFingerId)
                        {
                            _yaw += t.deltaPosition.x * CameraSensitivity;
                            _pitch = Mathf.Clamp(_pitch - t.deltaPosition.y * CameraSensitivity, MinPitch, MaxPitch);
                        }
                        break;

                    case TouchPhase.Stationary:
                        if (t.fingerId == _lookFingerId && !_holdTriggered)
                        {
                            float elapsed = Time.unscaledTime - _tapStartTime;
                            if (elapsed >= HoldThresholdSeconds && Vector2.Distance(t.position, _tapStartPos) < 25f)
                            {
                                _holdTriggered = true;
                                TryRaycastInteract(t.position, isHold: true);
                            }
                        }
                        break;

                    case TouchPhase.Ended:
                    case TouchPhase.Canceled:
                        if (t.fingerId == _moveFingerId)
                        {
                            _moveFingerId = -1;
                            _moveDelta = Vector2.zero;
                        }
                        else if (t.fingerId == _lookFingerId)
                        {
                            float elapsed = Time.unscaledTime - _tapStartTime;
                            if (!_holdTriggered && elapsed < HoldThresholdSeconds && Vector2.Distance(t.position, _tapStartPos) < 25f)
                            {
                                TryRaycastInteract(t.position, isHold: false);
                            }
                            _lookFingerId = -1;
                        }
                        break;
                }
            }
        }

        private void HandlePinchZoom(Touch t0, Touch t1)
        {
            if (PlayerCamera == null) return;
            Vector2 prev0 = t0.position - t0.deltaPosition;
            Vector2 prev1 = t1.position - t1.deltaPosition;

            float prevMag = (prev0 - prev1).magnitude;
            float currMag = (t0.position - t1.position).magnitude;
            float diff = prevMag - currMag;

            PlayerCamera.fieldOfView = Mathf.Clamp(
                PlayerCamera.fieldOfView + diff * PinchZoomSpeed,
                MinFov,
                MaxFov
            );
        }

        private void ApplyMovement()
        {
            if (PlayerController == null) return;

            if (PlayerController.isGrounded && _verticalVelocity < 0f)
            {
                _verticalVelocity = -2f;
            }
            _verticalVelocity += Gravity * Time.deltaTime;

            Vector3 forward = PlayerController.transform.forward * _moveDelta.y;
            Vector3 right = PlayerController.transform.right * _moveDelta.x;
            Vector3 move = (forward + right) * MoveSpeed + Vector3.up * _verticalVelocity;

            PlayerController.Move(move * Time.deltaTime);
        }

        private void ApplyCameraRotation()
        {
            if (PlayerController != null)
            {
                PlayerController.transform.rotation = Quaternion.Euler(0f, _yaw, 0f);
            }
            if (CameraPivot != null)
            {
                CameraPivot.localRotation = Quaternion.Euler(_pitch, 0f, 0f);
            }
        }

        private void TryRaycastInteract(Vector2 screenPosition, bool isHold)
        {
            if (PlayerCamera == null) return;

            Ray ray = PlayerCamera.ScreenPointToRay(screenPosition);
            if (Physics.Raycast(ray, out RaycastHit hit, InteractionDistance))
            {
                InteractiveObject target = hit.collider.GetComponentInParent<InteractiveObject>();
                if (target != null)
                {
                    TriggerHaptic();
                    target.Interact(isHold);
                    OnObjectInteracted?.Invoke(target, isHold);
                }
            }
        }

        public void TriggerHaptic()
        {
            if (!HapticsEnabled) return;
#if UNITY_ANDROID && !UNITY_EDITOR
            Handheld.Vibrate();
#endif
        }
    }
}
