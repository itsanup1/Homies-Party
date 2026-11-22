using UnityEngine;

namespace HomiesParty.HideSeek.CameraSystems
{
    /// <summary>
    /// Smooth third-person orbit camera with sphere-cast collision detection to prevent clipping through walls.
    /// Supports touch swipe rotation and keyboard/mouse fallbacks.
    /// </summary>
    public class ThirdPersonOrbitCamera : MonoBehaviour
    {
        [Header("Target Tracking")]
        [SerializeField] private Transform _target;
        [SerializeField] private Vector3 _targetOffset = new Vector3(0f, 1.3f, 0f);

        [Header("Distance & Collision")]
        [SerializeField] private float _defaultDistance = 4.2f;
        [SerializeField] private float _minDistance = 1.0f;
        [SerializeField] private float _maxDistance = 6.0f;
        [SerializeField] private float _collisionRadius = 0.25f;
        [SerializeField] private LayerMask _collisionMask = ~0; // Collide with default geometry

        [Header("Rotation Tuning")]
        [SerializeField] private float _yawSpeed = 120f;
        [SerializeField] private float _pitchSpeed = 80f;
        [SerializeField] private float _minPitch = -20f;
        [SerializeField] private float _maxPitch = 70f;
        [SerializeField] private float _smoothTime = 0.05f;

        private float _currentYaw = 0f;
        private float _currentPitch = 18f;
        private float _targetDistance;
        private float _currentDistance;
        private float _distanceVelocity;

        private Vector3 _currentVelocity;

        public Transform Target
        {
            get => _target;
            set => _target = value;
        }

        private void Start()
        {
            _targetDistance = _defaultDistance;
            _currentDistance = _defaultDistance;

            if (_target != null)
            {
                _currentYaw = _target.eulerAngles.y;
            }
        }

        public void AddRotationInput(float yawDelta, float pitchDelta)
        {
            _currentYaw += yawDelta;
            _currentPitch -= pitchDelta;
            _currentPitch = Mathf.Clamp(_currentPitch, _minPitch, _maxPitch);
        }

        private void LateUpdate()
        {
            if (_target == null) return;

            // Optional mouse orbit fallback for Editor testing
            #if UNITY_EDITOR || UNITY_STANDALONE
            if (Input.GetMouseButton(1))
            {
                float mouseX = Input.GetAxis("Mouse X") * _yawSpeed * 0.02f;
                float mouseY = Input.GetAxis("Mouse Y") * _pitchSpeed * 0.02f;
                AddRotationInput(mouseX, mouseY);
            }
            #endif

            Vector3 pivot = _target.position + _targetOffset;
            Quaternion rotation = Quaternion.Euler(_currentPitch, _currentYaw, 0f);
            Vector3 desiredDir = rotation * -Vector3.forward;

            // Spherecast collision prevention
            float targetDist = _targetDistance;
            Ray ray = new Ray(pivot, desiredDir);
            RaycastHit hit;

            if (Physics.SphereCast(ray, _collisionRadius, out hit, _targetDistance, _collisionMask, QueryTriggerInteraction.Ignore))
            {
                // Pull camera forward in front of obstacle
                targetDist = Mathf.Clamp(hit.distance - _collisionRadius, _minDistance, _maxDistance);
            }

            _currentDistance = Mathf.SmoothDamp(_currentDistance, targetDist, ref _distanceVelocity, _smoothTime);

            Vector3 finalPos = pivot + desiredDir * _currentDistance;
            transform.position = finalPos;
            transform.LookAt(pivot);
        }
    }
}
