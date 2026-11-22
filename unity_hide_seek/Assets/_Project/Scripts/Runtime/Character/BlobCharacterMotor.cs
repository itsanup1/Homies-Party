using UnityEngine;
using HomiesParty.HideSeek.UI;
using HomiesParty.HideSeek.CameraSystems;

namespace HomiesParty.HideSeek.Character
{
    /// <summary>
    /// Kinematic CharacterController motor for the blob protagonist.
    /// Provides smooth acceleration, rotation aligned to camera yaw, gravity, jump, and squishy blob deformation.
    /// </summary>
    [RequireComponent(typeof(CharacterController))]
    public class BlobCharacterMotor : MonoBehaviour
    {
        [Header("Movement Tuning")]
        [SerializeField] private float _walkSpeed = 4.5f;
        [SerializeField] private float _sprintSpeed = 7.0f;
        [SerializeField] private float _rotationSpeed = 720f;
        [SerializeField] private float _acceleration = 18f;
        [SerializeField] private float _deceleration = 24f;

        [Header("Physics Tuning")]
        [SerializeField] private float _gravity = -18.0f;
        [SerializeField] private float _jumpHeight = 1.3f;
        [SerializeField] private float _groundedCheckOffset = 0.1f;

        [Header("Input Controls")]
        [SerializeField] private VirtualJoystick _joystick;
        [SerializeField] private TouchOrbitZone _touchOrbit;
        [SerializeField] private ThirdPersonOrbitCamera _orbitCamera;

        [Header("Blob Visual Squash & Stretch")]
        [SerializeField] private Transform _visualRoot;
        [SerializeField] private float _squashAmount = 0.18f;
        [SerializeField] private float _squashSpeed = 12f;

        private CharacterController _controller;
        private Vector3 _velocity;
        private float _verticalVelocity;
        private bool _isGrounded;
        private Vector3 _currentMoveDir;

        private Vector3 _baseScale = Vector3.one;

        public bool IsGrounded => _isGrounded;
        public float CurrentSpeed => _currentMoveDir.magnitude;

        private void Awake()
        {
            _controller = GetComponent<CharacterController>();
            if (_visualRoot == null)
            {
                Transform visual = transform.Find("Visual");
                _visualRoot = visual != null ? visual : transform;
            }
            _baseScale = _visualRoot.localScale;
        }

        private void Start()
        {
            // Auto-locate scene references if not wired up in Inspector
            if (_joystick == null) _joystick = FindFirstObjectByType<VirtualJoystick>();
            if (_touchOrbit == null) _touchOrbit = FindFirstObjectByType<TouchOrbitZone>();
            if (_orbitCamera == null) _orbitCamera = FindFirstObjectByType<ThirdPersonOrbitCamera>();

            if (_orbitCamera != null && _orbitCamera.Target == null)
            {
                _orbitCamera.Target = this.transform;
            }
        }

        private void Update()
        {
            HandleCameraTouchInput();
            HandleMovement();
            AnimateBlobSquash();
        }

        private void HandleCameraTouchInput()
        {
            if (_orbitCamera != null && _touchOrbit != null && _touchOrbit.IsDragging)
            {
                Vector2 delta = _touchOrbit.Delta;
                _orbitCamera.AddRotationInput(delta.x, delta.y);
            }
        }

        private void HandleMovement()
        {
            _isGrounded = _controller.isGrounded;
            if (_isGrounded && _verticalVelocity < 0f)
            {
                _verticalVelocity = -2f; // Slight downward snap
            }

            // Gather inputs (Joystick primary, keyboard WASD fallback)
            float inputX = _joystick != null ? _joystick.Horizontal : 0f;
            float inputY = _joystick != null ? _joystick.Vertical : 0f;

            #if UNITY_EDITOR || UNITY_STANDALONE
            if (Mathf.Approximately(inputX, 0f) && Mathf.Approximately(inputY, 0f))
            {
                inputX = Input.GetAxisRaw("Horizontal");
                inputY = Input.GetAxisRaw("Vertical");
            }
            #endif

            Vector3 inputVector = new Vector3(inputX, 0f, inputY);
            float targetMagnitude = Mathf.Clamp01(inputVector.magnitude);

            // Compute camera-relative forward and right vectors
            Transform camTransform = _orbitCamera != null ? _orbitCamera.transform : (Camera.main != null ? Camera.main.transform : null);
            Vector3 camForward = camTransform != null ? camTransform.forward : Vector3.forward;
            Vector3 camRight = camTransform != null ? camTransform.right : Vector3.right;
            camForward.y = 0f;
            camRight.y = 0f;
            camForward.Normalize();
            camRight.Normalize();

            Vector3 desiredDir = (camRight * inputX + camForward * inputY);
            if (desiredDir.sqrMagnitude > 0.001f)
            {
                desiredDir.Normalize();
            }

            // Smooth movement acceleration
            float targetSpeed = _walkSpeed * targetMagnitude;
            float accelRate = (targetSpeed > _currentMoveDir.magnitude) ? _acceleration : _deceleration;
            _currentMoveDir = Vector3.MoveTowards(_currentMoveDir, desiredDir * targetSpeed, accelRate * Time.deltaTime);

            // Smooth face rotation towards movement direction
            if (_currentMoveDir.sqrMagnitude > 0.05f)
            {
                Quaternion targetRot = Quaternion.LookRotation(_currentMoveDir.normalized, Vector3.up);
                transform.rotation = Quaternion.RotateTowards(transform.rotation, targetRot, _rotationSpeed * Time.deltaTime);
            }

            // Gravity calculation
            _verticalVelocity += _gravity * Time.deltaTime;

            Vector3 finalMove = _currentMoveDir;
            finalMove.y = _verticalVelocity;

            _controller.Move(finalMove * Time.deltaTime);
        }

        private void AnimateBlobSquash()
        {
            if (_visualRoot == null) return;

            // Subtle dynamic breathing and running squash & stretch
            float speedRatio = Mathf.Clamp01(_currentMoveDir.magnitude / _walkSpeed);
            float bounce = Mathf.Sin(Time.time * _squashSpeed * (1f + speedRatio * 0.8f)) * _squashAmount * speedRatio;

            Vector3 targetScale = new Vector3(
                _baseScale.x * (1f + bounce * 0.5f),
                _baseScale.y * (1f - bounce),
                _baseScale.z * (1f + bounce * 0.5f)
            );

            _visualRoot.localScale = Vector3.Lerp(_visualRoot.localScale, targetScale, Time.deltaTime * 15f);
        }

        public void Jump()
        {
            if (_isGrounded)
            {
                _verticalVelocity = Mathf.Sqrt(_jumpHeight * -2f * _gravity);
            }
        }
    }
}
