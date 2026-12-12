-- Incrément I4 : schéma Postgres Supabase & politiques RLS strictes (US-T1, T3, T4, A7)
-- L'application mobile (rôles anon/authenticated) ne peut QUE insérer (idempotence UUIDv7
-- via ON CONFLICT (id) DO NOTHING). Aucune lecture, modification ni suppression n'est autorisée
-- depuis l'application. Le back-office Streamlit lit en lecture seule avec la clé service_role
-- conservée hors du code mobile.

CREATE TABLE IF NOT EXISTS public.measurements (
  id uuid PRIMARY KEY,
  payload jsonb NOT NULL,
  received_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT measurements_payload_object CHECK (jsonb_typeof(payload) = 'object'),
  CONSTRAINT measurements_payload_id_match CHECK ((payload ->> 'id')::uuid = id)
);

CREATE INDEX IF NOT EXISTS idx_measurements_benchmark_run
  ON public.measurements ((payload ->> 'benchmarkRunId'));

CREATE INDEX IF NOT EXISTS idx_measurements_provenance
  ON public.measurements ((payload ->> 'provenance'));

CREATE INDEX IF NOT EXISTS idx_measurements_use_case
  ON public.measurements ((payload ->> 'useCase'));

CREATE TABLE IF NOT EXISTS public.benchmark_runs (
  id uuid PRIMARY KEY,
  started_at timestamptz NOT NULL,
  completed_at timestamptz,
  status text NOT NULL CHECK (status IN ('running', 'completed', 'cancelled', 'failed')),
  total_questions integer NOT NULL CHECK (total_questions > 0),
  completed_questions integer NOT NULL DEFAULT 0 CHECK (completed_questions >= 0),
  device_model text,
  received_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_benchmark_runs_status
  ON public.benchmark_runs (status, started_at DESC);

ALTER TABLE public.measurements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.benchmark_runs ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.measurements FROM anon, authenticated;
REVOKE ALL ON TABLE public.benchmark_runs FROM anon, authenticated;

GRANT INSERT ON TABLE public.measurements TO anon, authenticated;
GRANT INSERT ON TABLE public.benchmark_runs TO anon, authenticated;

DROP POLICY IF EXISTS app_insert_only_measurements ON public.measurements;
CREATE POLICY app_insert_only_measurements
  ON public.measurements
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (
    payload ? 'id'
    AND (payload ->> 'id')::uuid = id
  );

DROP POLICY IF EXISTS app_insert_only_benchmark_runs ON public.benchmark_runs;
CREATE POLICY app_insert_only_benchmark_runs
  ON public.benchmark_runs
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (true);

-- Vue lecture seule réservée au back-office (service_role) :
-- exclut toute mesure associée à une série non terminée.
CREATE OR REPLACE VIEW public.completed_measurements_v AS
SELECT
  m.id,
  m.payload,
  m.received_at,
  br.status AS benchmark_status,
  br.device_model
FROM public.measurements AS m
LEFT JOIN public.benchmark_runs AS br
  ON (m.payload ->> 'benchmarkRunId')::uuid = br.id
WHERE (m.payload ->> 'benchmarkRunId') IS NULL
   OR br.status = 'completed'
ORDER BY m.id ASC;
