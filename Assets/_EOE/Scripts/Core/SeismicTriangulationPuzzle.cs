using System;
using UnityEngine;

namespace SuPraStudio.EchoesOfEarth.Core
{
    [Serializable]
    public struct SeismicStation
    {
        public string StationName;
        public Vector2 MapCoordinatesKm;
        public float ObservedDeltaTimeSeconds; // (t_S - t_P)
        public float PlayerEstimatedRadiusKm;
    }

    /// <summary>
    /// Level 1 (Outpost Zero) Scientific Puzzle:
    /// Players calculate real epicenter distances from P-wave and S-wave arrival time deltas:
    ///     distance = delta_t * (v_p * v_s) / (v_p - v_s)
    /// Using crustal velocities v_p = 6.0 km/s and v_s = 3.5 km/s => factor = 8.4 km/s.
    /// </summary>
    public class SeismicTriangulationPuzzle : MonoBehaviour
    {
        [Header("Real Crustal Wave Velocities (km/s)")]
        public float PWaveVelocityKmPerSec = 6.0f;
        public float SWaveVelocityKmPerSec = 3.5f;
        public float ToleranceKm = 1.5f;

        [Header("3 Field Monitoring Stations")]
        public SeismicStation[] Stations = new SeismicStation[3];

        public event Action<Vector2> OnEpicenterTriangulated;

        public float ComputeTrueDistanceKm(float deltaTimeSeconds)
        {
            float denom = Mathf.Max(0.01f, PWaveVelocityKmPerSec - SWaveVelocityKmPerSec);
            return deltaTimeSeconds * (PWaveVelocityKmPerSec * SWaveVelocityKmPerSec) / denom;
        }

        public void SetPlayerRadius(int stationIndex, float radiusKm)
        {
            if (stationIndex < 0 || stationIndex >= Stations.Length) return;
            Stations[stationIndex].PlayerEstimatedRadiusKm = Mathf.Max(0f, radiusKm);
            EvaluateSolution();
        }

        public bool EvaluateSolution()
        {
            if (Stations == null || Stations.Length < 3) return false;

            for (int i = 0; i < 3; i++)
            {
                float expected = ComputeTrueDistanceKm(Stations[i].ObservedDeltaTimeSeconds);
                if (Mathf.Abs(Stations[i].PlayerEstimatedRadiusKm - expected) > ToleranceKm)
                {
                    return false;
                }
            }

            Vector2 epicenter = SolveTrilateration2D(
                Stations[0].MapCoordinatesKm, ComputeTrueDistanceKm(Stations[0].ObservedDeltaTimeSeconds),
                Stations[1].MapCoordinatesKm, ComputeTrueDistanceKm(Stations[1].ObservedDeltaTimeSeconds),
                Stations[2].MapCoordinatesKm, ComputeTrueDistanceKm(Stations[2].ObservedDeltaTimeSeconds)
            );

            if (GameStateManager.Instance != null)
            {
                GameStateManager.Instance.UnlockJournalEntry(new JournalEntry
                {
                    Id = "sci_seismology_triangulation",
                    Title = "Seismic Triangulation (P-Wave vs S-Wave)",
                    Summary = "Primary (P) waves travel faster through Earth's crust (~6.0 km/s) than Secondary (S) waves (~3.5 km/s). Measuring the arrival delay at three stations pinpoints the exact epicenter.",
                    IsVerifiedScience = true
                });
                GameStateManager.Instance.SetCuriosityPhase(CuriosityPhase.Overcome);
            }

            OnEpicenterTriangulated?.Invoke(epicenter);
            return true;
        }

        private static Vector2 SolveTrilateration2D(
            Vector2 p1, float r1,
            Vector2 p2, float r2,
            Vector2 p3, float r3)
        {
            float A = 2f * (p2.x - p1.x);
            float B = 2f * (p2.y - p1.y);
            float C = r1 * r1 - r2 * r2 - p1.x * p1.x + p2.x * p2.x - p1.y * p1.y + p2.y * p2.y;
            float D = 2f * (p3.x - p2.x);
            float E = 2f * (p3.y - p2.y);
            float F = r2 * r2 - r3 * r3 - p2.x * p2.x + p3.x * p3.x - p2.y * p2.y + p3.y * p3.y;

            float det = A * E - B * D;
            if (Mathf.Abs(det) < 1e-5f)
            {
                return (p1 + p2 + p3) / 3f;
            }

            float x = (C * E - F * B) / det;
            float y = (A * F - D * C) / det;
            return new Vector2(x, y);
        }
    }
}
