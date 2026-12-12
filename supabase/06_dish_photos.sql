-- Zaiqa · 06 · real photos for the 22 starter dishes
-- Photos: Wikimedia Commons (free licences, see PHOTO_CREDITS.md), stored in this project's Storage.
-- Safe to run more than once. Dishes added later by AI scans keep their own photo.

update dishes d
set image_url = v.url
from (values
  ('Aloo Anday', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-anday.jpg'),
  ('Aloo Gobhi', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-gobhi.jpg'),
  ('Aloo Paratha', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-paratha.jpg'),
  ('Aloo Samosa', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/aloo-samosa.jpg'),
  ('Beef Nihari', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/beef-nihari.jpg'),
  ('Bhindi Masala', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/bhindi-masala.jpg'),
  ('Chana Chaat', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chana-chaat.jpg'),
  ('Chana Daal', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chana-daal.jpg'),
  ('Chicken Biryani', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chicken-biryani.jpg'),
  ('Chicken Jalfrezi', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chicken-jalfrezi.jpg'),
  ('Chicken Karahi', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/chicken-karahi.jpg'),
  ('Daal Chawal', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/daal-chawal.jpg'),
  ('Desi Omelette', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/desi-omelette.jpg'),
  ('Egg Fried Rice', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/egg-fried-rice.jpg'),
  ('Halwa Puri', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/halwa-puri.jpg'),
  ('Keema Matar', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/keema-matar.jpg'),
  ('Kheer', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/kheer.jpg'),
  ('Lahori Fried Fish', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/lahori-fried-fish.jpg'),
  ('Pakoray', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/pakoray.jpg'),
  ('Sarson Ka Saag', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/sarson-ka-saag.jpg'),
  ('Sheer Khurma', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/sheer-khurma.jpg'),
  ('Yakhni Pulao', 'https://odjpnorrsozradlcrlwy.supabase.co/storage/v1/object/public/scans/65c6d02c-0741-4111-b117-553b1d2e276f/dishes/yakhni-pulao.jpg')
) as v(name, url)
where lower(d.name) = lower(v.name)
  and d.source = 'seed';

-- Check: every starter dish should now have a photo (expect 22)
select count(*) as dishes_with_photo from dishes where source = 'seed' and image_url is not null;
