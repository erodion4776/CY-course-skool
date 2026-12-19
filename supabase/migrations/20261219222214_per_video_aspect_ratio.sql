-- Store display aspect ratio independently for each course introduction and lesson video.
-- "auto" preserves the source video's natural dimensions where the player can read them.
ALTER TABLE public.courses
  ADD COLUMN IF NOT EXISTS intro_video_aspect_ratio text NOT NULL DEFAULT 'auto';

ALTER TABLE public.lessons
  ADD COLUMN IF NOT EXISTS video_aspect_ratio text NOT NULL DEFAULT 'auto';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'courses_intro_video_aspect_ratio_check'
      AND conrelid = 'public.courses'::regclass
  ) THEN
    ALTER TABLE public.courses
      ADD CONSTRAINT courses_intro_video_aspect_ratio_check
      CHECK (intro_video_aspect_ratio IN ('auto', '16:9', '9:16', '1:1', '4:5'));
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'lessons_video_aspect_ratio_check'
      AND conrelid = 'public.lessons'::regclass
  ) THEN
    ALTER TABLE public.lessons
      ADD CONSTRAINT lessons_video_aspect_ratio_check
      CHECK (video_aspect_ratio IN ('auto', '16:9', '9:16', '1:1', '4:5'));
  END IF;
END $$;
