# من البيت · Min Al-Bait

An Arabic Flutter app for a home-cooking marketplace, with buyer, cook, and admin workspaces.

## Food category images

The five transparent thumbnails in `assets/categories/` were generated with the built-in ImageGen tool using the same prompt and the corresponding subject below.

- `daily.png` Damascene shākriyeh, creamy ivory yogurt stew with a few tender lamb cubes and browned pine nuts next to a neat white rice mound, parsley garnish.
- `appetizers.png` Syrian yabraq, a small tidy arrangement of five glossy olive-green rolled stuffed grape leaves with a fresh lemon wedge.
- `bakery.png` Three small Syrian spinach fatayer, distinct golden-baked triangular pastry pockets with softly crimped edges and a small hint of deep green spinach.
- `sweets.png` Four small Syrian pistachio baklava diamonds, visibly flaky golden pastry and green crushed pistachios.
- `pantry.png` A charming unlabeled squat clear glass jar of Syrian makdous, small dark purple stuffed baby eggplants visible through warm olive oil, with an olive-green fabric lid, sitting on a small ivory saucer.

```text
Use case: photorealistic-natural. Asset type: a small tappable category thumbnail for Min Al-Bayt, a Syrian home-cooking marketplace. Primary request: [subject]. Original, beautifully readable restaurant menu photography. The food is neatly served on a single round warm-ivory ceramic plate with a thin muted forest-green rim, unless the subject already specifies a saucer. Camera: elevated near-overhead view, around 20 degrees off perfectly top-down. Composition: centered isolated round silhouette, hero food fills the plate, object occupies 83% of a square canvas, all edges visible with clear even padding. Lighting: very soft warm window light from upper left and tiny contact shadows only. Color palette: ivory ceramics, forest green details, golden home-cooked food. True transparent background behind the entire cutout. Readable at 64px in a warm ivory UI. No other objects, no utensils, no table, no hands, no typography, logos, labels or watermarks.
```

## Run the app

Open the extracted `damascus_food` folder in a terminal with the current stable Flutter SDK on your PATH.

```sh
flutter pub get
flutter run -d chrome
```

For Android, start an emulator or connect a phone, then use `flutter devices` and `flutter run -d <device-id>`. iOS builds require macOS and Xcode.

## Backend and dashboards

The app uses the Min Al-Bait Render API by default. Override the host with `--dart-define=API_BASE_URL=http://localhost:8000` for a local backend. Use an HTTPS web deployment for browser sessions. On Android emulators, use the host machine address appropriate for the emulator.

- Buyers sign in through WhatsApp OTP, manage their account and saved addresses, and place cash-on-delivery orders from approved kitchens. Orders and tracking use server totals and statuses. The server calculates the delivery fee when the order is placed.
- The notification bell opens recent order updates and shows kitchen approval to the signed-in applicant. Opening the approval clears its unread indicator. The preview shares application status between tabs on the same origin and browser profile. Email, WhatsApp, and device push notifications require a backend integration.
- Visitors can browse before signing in. The connected build sends a six-digit WhatsApp code to the buyer's phone. In the preview, enter a test number and use the on-screen demo code `012345`.
- **طلب فتح مطبخ** is separate from buyer sign-in. After signing in with a test number, open `/#/admin` in the preview to review the kitchen application and set a test email and password. The applicant then signs in through `/#/cook-sign-in`. The connected API grants cook access to existing approved phone accounts and does not provide cook email authentication or credential provisioning.
- In the preview, sign in with the kitchen's contact number to open **مطبخي** and delete it. Older local kitchens with no assigned number can be linked from the same browser. Deletion removes the menu and preorder windows, cancels active preview orders for that kitchen, and keeps order history. The supplied live API does not expose a kitchen deletion endpoint.
- Open **حسابي → لوحة المطبخ** or `/#/cook` to apply for a kitchen. An approved cook can manage dishes, visibility, cuisines, and incoming orders. The order workflow supports acceptance, rejection, preparation, and marking ready for pickup.
- Accounts with the backend `admin` role see **لوحة الإدارة** in **حسابي** or can open `/#/admin`. **المطابخ** lists all available kitchen statuses, shows their owners, and lets admins review pending applications. Admins also manage categories, cuisines, and roles by user UUID. The supplied API has no admin endpoint to list customer accounts or orders across kitchens.
- The API exposes a public menu by kitchen UUID. Cooks can copy a menu link from their dashboard. The optional `PUBLIC_APP_URL` build define gives mobile cook builds the public web address for shared links.

### Test the connected release

#### تجربة الطلب من جهازين

ابنِ نسخة مرتبطة بالسيرفر من دون أطباق محلية حتى لا يلتبس طلب المعاينة بالطلب الحقيقي.

```sh
flutter build web --release --no-web-resources-cdn --web-content-hash --output build/two-device-release --dart-define=APP_PREVIEW=false --dart-define=INCLUDE_SAMPLE_KITCHENS=false
```

استضف ملفات النسخة المبنية فقط على رابط HTTPS واحد. يقرأ التطبيق من `https://min-albait.onrender.com/api/v1`. عند تغيير الخادم مرّر عنوانه في `API_BASE_URL` من دون اللاحقة `/api/v1` وأعد البناء. تأكد أن الخادم يسمح بطلبات المتصفح من أصل رابط التجربة الحالي، بما فيها طلبات OPTIONS وترويسة Authorization.

1. افتح الرابط على جهاز الطباخ وسجّل برقم حساب معتمد له دور `cook`. ادخل إلى `/#/cook`، افتح المطبخ وتأكد من وجود طبق نشط ومن رصيد يغطي عمولة الطلب. اترك لوحة المطبخ مفتوحة.
2. على الجهاز الثاني سجّل برقم زبون مختلف. احفظ دبوس عنوان في نفس المدينة ضمن مسافة تغطيها شريحة توصيل مفعّلة، واختر طبقاً وأضف ملاحظة ثم راجع الطلب وأكّده.
3. طابق رقم الطلب والكميات والملاحظة والإجمالي بين الجهازين. تابع من `/#/orders`. تتحدث اللوحة كل خمس ثوانٍ ويتحدث تتبّع الطلب النشط كل أربع ثوانٍ أثناء الاستخدام، ويستأنف التحديث عند العودة للتطبيق.
4. اقبل من لوحة المطبخ وحدد وقت التحضير. تأكد من ظهور الوقت عند الزبون واختفاء الإلغاء، ثم اضغط «بدء التحضير» و«جاهز للاستلام». الاستلام والتسليم الفعليان يتطلبان خدمات المندوب.
5. جرّب طلباً منفصلاً للإلغاء قبل القبول، وطلباً آخر للرفض من المطبخ. إذا انقطع الاتصال عند الإرسال راجع «طلباتي» قبل إعادة المحاولة. يحتفظ التطبيق بمعرّف المحاولة للسلة نفسها ضمن الجلسة عند توفر التخزين، وعلى الخادم احترام `client_request_id`.

يشغّل `flutter test test/two_device_orders_test.dart` جلستين معزولتين مع خادم محاكى. فحص واتساب والاتصال الفعلي يتطلب تجربة الجهازين أعلاه.

#### Temporary testing link

After building `build/two-device-release` as above, use Python 3.10+ and install `cloudflared` on your PATH. From the project root run one of these commands.

```sh
python tools/quick_tunnel/share_release.py --orders --local-only
python tools/quick_tunnel/share_release.py --orders
```

The second command opens a temporary public Cloudflare Quick Tunnel to the release files only. Keep the terminal open while testing and press Ctrl+C to stop sharing. The startup checks target the default backend. The backend service is maintained separately.

#### Optional sample menus

Build the customer and cook web app with `flutter build web --release --no-web-resources-cdn --web-content-hash --output build/cloudflare-api-verified --dart-define=INCLUDE_SAMPLE_KITCHENS=true`. For a live-only catalog, omit the sample flag. Share only compiled web assets from a static server. Use a separate deployment for the administration project.

Add `--dart-define=INCLUDE_SAMPLE_KITCHENS=true` to the connected customer build to show the bundled Umm Ahmad, Al Yasmin, and Sit Al Sham menus. Orders from these menus use an example delivery address and are saved in the current browser or device under the current account or guest session. WhatsApp sign-in and checkout for connected kitchens use the API.

The backend operator manages approval, role assignment, wallet top-ups, active cities, and delivery fee tiers in the separate admin workflow. Verify that WhatsApp delivery is configured on the backend. Approval grants the cook role on the existing account. The application form needs a nonempty list from `GET /api/v1/cities`.

A live checkout test needs an active city, an approved kitchen in that city with an active dish, a customer address in the same city, and a delivery fee tier covering the address. Customers select a delivery pin on Google Maps or request their device location. Street and building details are optional. If the street is blank, the app sends a generic map-pin label to satisfy the API's required street field and stores the exact coordinates with it. When only one city is active, the address form selects it automatically. The web location prompt requires HTTPS outside localhost.

To enable the embedded map, enable the Google Maps API for the target platform in a billing-enabled Google Cloud project. Use a key restricted to the website origins for the Maps JavaScript API, the signed app for Maps SDK for Android, or the bundle ID for Maps SDK for iOS. Pass each target's key in a local JSON file containing `{"GOOGLE_MAPS_KEY":"YOUR_RESTRICTED_KEY"}` using `--dart-define-from-file=/path/to/local-maps.json`. Keep that file out of source archives. For example, build the web app with `flutter build web --dart-define-from-file=/path/to/local-maps.json`, then publish `build/web`. Include localhost and the deployed site as allowed origins if both will use the same web key. Builds without a key let customers use device location or enter the coordinates of a Google Maps pin.

The kitchen form collects a required area name and optional area description. The preview stores both fields locally. The connected form lets the applicant choose their device location from the kitchen and sends the coordinates required by the API. The current server stores the area text together with the kitchen bio. For a foreground-only iOS build with Swift Package Manager, use `BYPASS_PERMISSION_LOCATION_ALWAYS=1 flutter build ios`.

Home and Explore read approved kitchens from `GET /api/v1/kitchens` and active dishes from `GET /api/v1/kitchens/{public_id}/dishes`. Opening a kitchen reads `GET /api/v1/kitchens/{public_id}`. The sample build displays a retry action if the directory fails. Pull down to refresh the catalog. The public response includes the cook name and kitchen coordinates. The kitchen application can be edited only while pending or rejected.

Live checkout supports immediate cash orders. The customer can cancel a placed order from My Orders. A closed kitchen can receive orders, but the cook must open it before accepting. Approved cooks can update the open flag, read their SYP wallet balance, set optional dish preparation minutes and provide an estimate when accepting. The tracker displays the returned readiness time separately from arrival. Scheduled orders, promotions, review submission, reports, simulated driver actions, and photo uploads have no live endpoints in this contract. Favorites stay local to each account and browser.

Under **حسابي**, support tickets and app ratings save on the current device under the current account, or as a guest. The app can open each ticket in WhatsApp with its reference and details filled in. The support screen can also start a chat with a fresh draft. The user presses Send in WhatsApp. The supplied API has no ticket inbox or shared app ratings endpoint.

Run the local preview with the bundled Umm Ahmad kitchen:

```sh
flutter run -d chrome --dart-define=APP_PREVIEW=true
```

Open `/#/welcome` in that build to try guest browsing or file a kitchen application. Preview kitchens, dishes, photos, and orders are saved on the current browser or device across reloads. The web preview lets a cook add a cover when creating a kitchen or editing its profile. The cover and description appear on the buyer's kitchen page, and the cover appears in Home and Explore. Cooks can pick a dish photo, enter its preparation time, and pause immediate orders using **استقبال الطلبات**.

The cook's **المواعيد** tab publishes dated preorder windows, with start and end times and a capacity. The buyer's basket uses those windows. The preview validates the current window and capacity when placing the order. The cook can stop new bookings while keeping existing bookings. Canceled and rejected orders release capacity. The UI uses the preview device's time zone. Cross-device booking and scheduling require backend endpoints and server-side capacity checks.

The welcome dialog appears on first launch and remembers dismissal on the current device or browser. **حسابي → عن من البيت** explains the app at any time.

In the preview, orders advance only through manual actions in the kitchen's Orders tab. The cook confirms a preparation time when accepting an order, then explicitly starts preparation and marks it ready. The preview also has manual demo delivery actions. The live backend continues to handle cook actions through ready for pickup. Live preparation times use `prep_minutes` and `estimated_ready_at`.

Dio transport is in `lib/core/network/`. Auth and saved-address providers live under `lib/features/account/`, server and preview order repositories under `lib/features/checkout/`, and role-gated dashboards under `lib/features/management/`.

## Sign-in logo

The transparent mark is `assets/brand/min-al-bayt-transparent.png`, prepared from the original artwork with the built-in ImageGen tool.

> Remove only the cream paper background from the supplied original من البيت logo and return the mark on true transparency. Keep the Arabic lettering «من البيت», artwork, shapes, composition, green and orange colors exactly as supplied. Preserve clean transparent gaps inside letters, under the roof, and between logo elements. Do not redraw, re-typeset, recolor, add effects, or add decoration. Center the complete original mark, crop to its bounding box with only a narrow even transparent margin. The image is for a Flutter sign-in screen.

## Menu photos

The four standalone photographs were reconstructed with the built-in ImageGen tool using the supplied dish thumbnails. They are stored as square JPEG assets. The quantity controls are Flutter widgets that sit above these files.

### shakriye

Saved image `assets/kitchen/shakriye-clean.jpg`.

> Edit target is the attached thumbnail. Repair it into a sharp standalone square food photograph for a Syrian home-cooking menu. Keep the same close oblique view, rustic pale ceramic plate, creamy white shākriyeh yogurt stew with visible chunks of lamb on the left and separate fluffy rice on the right, scattered herbs, warm window light, and table setting. Restore the lower foreground and plate edge with natural sharp detail wherever the original thumbnail is blurred. Fill the entire 1:1 square with the photograph, including all four corners. Preserve the existing composition and food proportions. No UI, borders, rounded-corner cutouts, writing or watermarks.

### kibbeh

Saved image `assets/kitchen/kibbeh-clean.jpg`.

> Edit target is the attached thumbnail. Repair it into a sharp standalone square photograph for this same Syrian menu. Closely preserve the plate of golden-brown fried kibbeh and the two cut halves showing their minced meat filling, dark wood table, light side dish, warm daylight and the same close angle. Restore the blurred lower-left patch as continuous sharply resolved tabletop and plate detail. The natural photograph must reach all four corners. No UI, text, border, rounded cutouts or watermark.

### harraq

Saved image `assets/kitchen/harraq-clean.jpg`.

> Edit target is the attached thumbnail. Reconstruct this photographed dish as a clean full-bleed 1:1 menu photo. Keep the close view of the rustic bowl of Damascene harraq bi-isbao with brown lentils, short flat dough pieces, crisp fried bread, caramelized onions, coriander and pomegranate. Preserve the warm wooden table, photographic textures and soft natural light. Remove the whole baked-in header and footer, text, stars, dark strip and blurred spot. Continue the tabletop naturally into those areas. No typography, labels, rounded cutouts, badges, watermarks or controls.

### yabraq

Saved image `assets/kitchen/yabraq-clean.jpg`.

> Edit target is the attached partial top half of a thumbnail. Extend it into a sharp full-bleed square Syrian menu photo for yabrak. Preserve the eye-level close food angle, warm kitchen background with copper cookware and daylight, and green stuffed grape-leaf rolls and lemon visible in the source. Expand the foreground naturally with the rest of a generous ceramic plate densely arranged with cooked rolled grape leaves, a few lemon pieces and subtle olive oil shine. The 1:1 square must show a complete consistent photograph with natural detail through the bottom edge and every corner. No text, bands, UI, rounded cutouts or watermark.

The app bundles [Zain](https://github.com/google/fonts/tree/main/ofl/zain) under the SIL Open Font License in `assets/fonts/Zain-OFL.txt`.
