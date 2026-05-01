-- Delete old flood reports (older than 30 days)
-- Run this in Supabase SQL editor to clean up old data and improve performance

-- Check how many reports will be deleted
SELECT COUNT(*) as reports_to_delete
FROM public.flood_reports
WHERE created_at < now() - interval '30 days';

-- Delete reports older than 30 days
DELETE FROM public.flood_reports
WHERE created_at < now() - interval '30 days';

-- Optional: Delete reports older than 7 days if you want more aggressive cleanup
-- DELETE FROM public.flood_reports
-- WHERE created_at < now() - interval '7 days';

-- Verify remaining reports count
SELECT COUNT(*) as remaining_reports FROM public.flood_reports;

-- See the date range of remaining reports
SELECT 
  MIN(created_at) as oldest_report,
  MAX(created_at) as newest_report,
  COUNT(*) as total_reports
FROM public.flood_reports;
