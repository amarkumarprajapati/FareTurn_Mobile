# Bus Connect landing page brief

Copy this brief into your AI website builder. Attach the current APK and images listed below so it can use the real files.

## Build the landing page

Create a responsive, single-page website for **Bus Connect**, an Android app for groups that share bus rides. Group members check in on ride days. One volunteer covers the fare for a ride. Other riders select the dates they owe for and reimburse the volunteers in one weekly checkout.

Use navy, cobalt blue, pale sky blue, and white. Use the supplied blue bus imagery and blue app mark. Keep the photos prominent and use generous spacing, readable typography, rounded cards, and a small number of clear calls to action. Use brief fades and smooth anchor navigation. Honor reduced-motion preferences and keep buttons responsive during transitions.

## Page content

- **Header.** Use the Bus Connect mark and links to How it works, App preview, Help, and Download.
- **Hero.** Use the headline “Ride together. Settle up weekly.” Explain that riders pay ₹20 for each selected ride date. Include a **Download Android APK** button and a **Google Play · Coming soon** label. Use the blue bus photo.
- **How it works.** Build the five-step scroll walkthrough below. Use the photo of commuters boarding to introduce the section.
- **App preview.** Use the supplied screenshots to show Today with check-in, Weekly payments with two selected dates totaling ₹40, and a payment confirmation with both dates marked Paid. These screenshots use demo data. Label any additional recreated screens **Illustrated previews** and use fictional names and dates.
- **Download.** Link directly to the supplied APK and display **Android preview · Version 1.0.1 · Build 2 · 53.8 MiB**. Include Google Play coming soon as plain text with no store link. Use the APK exactly as supplied. It is a debug-signed test build.
- **Help and feedback.** Include expandable answers and a feedback form. Make both easy to find from the header and footer.

## Scroll walkthrough

On desktop, keep the phone preview sticky in one column while the five step cards scroll in the other. As each card enters the main reading area, highlight its matching step, crossfade the phone screen, and update a small progress indicator such as **Step 3 of 5**. Scrolling up should restore the earlier screen. Link each progress step to its card so visitors can jump directly to it.

On mobile, put each phone preview beneath its explanation and keep the page in normal vertical scrolling order. The walkthrough should feel quick to browse. Use compact cards, preserve the browser’s normal scrolling controls, and keep Download available from the header.

| Step | What to explain | What to show in the phone preview |
| --- | --- | --- |
| **1. Join your group** | Sign in and create a group or enter an invite code from your group owner. | A join-group screen with a fictional invite code, then the **Morning commute** group. |
| **2. Check in on ride days** | Open **Today** and tap **Mark I’m riding**. Repeat on the days you actually ride. | The Today card changes from **Mark I’m riding** to **Checked in**. |
| **3. One rider covers the fare** | A volunteer chooses **I’m paying today**. They can save their receiving UPI ID once and reuse it on later rides. | Show **Riya is paying today** on the rider’s screen and a small example of the payer’s **Receiving UPI ID** setting. Use a masked or fictional ID. |
| **4. Pick your dates and pay** | Open **Weekly payments**, choose a Monday–Sunday week, and select unpaid dates you checked in for. Each date costs ₹20. One checkout can reimburse different volunteers. | Select Monday and Wednesday, show a different volunteer for each date, and change the total from ₹20 to ₹40 as the second date is selected. End on **Pay now · ₹40**. |
| **5. Return and check the result** | Return to the app after checkout. Dates show **Paid** after the backend verifies the payment and transfers. If a payment is pending, refresh the same week before trying to pay again. | Show **Verifying payment** briefly in the illustration, then a confirmation with both selected dates marked **Paid**. Label the example as a walkthrough so it does not imply a real payment happened. |

After the final step, offer **Download Android APK** and link to help with pending payments.

## Framer Motion and visuals

- Build the new site in React with **Motion for React** (Framer Motion). Install the `motion` package and import from `motion/react`. Use `useInView` to activate step cards and `useScroll` for the walkthrough’s progress indicator. Keep the sticky layout in CSS. [Motion scroll animation guide](https://motion.dev/docs/react-scroll-animations)
- Use `AnimatePresence` to crossfade phone screens in a frame of consistent size. Aim for 180–240 ms transitions with short movements of about 8–12 px. Use `whileInView` for one-time image or card reveals, with no animation delay on the primary download button. [Motion scroll animation guide](https://motion.dev/docs/react-scroll-animations)
- Use the supplied photos for real-world context and the app screenshots in a consistent phone frame. Use matching illustrations for steps with no screenshot. Keep check marks, selected dates, the ₹40 total, and payment status legible. Keep all essential explanations as page text.
- Respect reduced motion with `useReducedMotion`. Switch previews immediately, remove movement and scroll effects, and keep every step readable in order. Test keyboard navigation, mobile scrolling, and both scroll directions. [Motion reduced-motion guide](https://motion.dev/docs/react-use-reduced-motion)

## Help topics

- **Installing the app.** Download the APK on an Android phone and open it. Android may ask permission to install from the browser.
- **Joining a group.** Ask the group owner for an invite code, sign in, and choose **Join group**.
- **Weekly payment.** Explain the ₹20 rate and selection of ride dates. Include the steps for refreshing a pending payment.
- **Receiving UPI ID.** On a ride where the user is the volunteer payer, open **Payer** and choose **Edit** beside **Receiving UPI ID**.
- **Support in the app.** **Need help?** appears on sign-in. **Help & feedback** is available in the main menu and Weekly payments.

## Connect the feedback form

Serve the website on the same HTTPS origin as the Go API. Route `/v1/` to the backend. Submit JSON to the relative endpoint `POST /v1/feedback`. The endpoint works without sign-in.

```json
{
  "category": "payments",
  "message": "I need help checking the status of this week's payment.",
  "email": "rider@example.com",
  "source": "website"
}
```

- Topic values are `account`, `rides`, `payments`, `suggestion`, and `other`. Require 10–1,500 characters for the trimmed message. Make email optional and tell visitors to leave passwords and UPI PINs out of messages.
- While sending, disable repeat submission and display **Sending…**. On HTTP 201 with a JSON `id`, show **Feedback sent** and display the reference. If the request fails, keep the draft and display the API error or a retry message. Announce feedback status to screen readers.
- For a local preview opened from disk, tell visitors that sending needs the hosted site or the app. Feedback is stored in the backend. Include no unverified contact address or reply-time promise.

## Use these files

| File | Purpose |
| --- | --- |
| [bus-connect-1.0.1.apk](landing/downloads/bus-connect-1.0.1.apk) | Android preview download |
| [blue-bus.jpg](landing/assets/blue-bus.jpg) | Wide hero image of a blue bus in the Western Ghats |
| [boarding.jpg](landing/assets/boarding.jpg) | Photo for the ride flow section |
| [bus-mark.png](landing/assets/bus-mark.png) | Blue brand mark and favicon |
| [01-sign-in.png](landing/assets/screenshots/01-sign-in.png) | Android sign-in screen |
| [02-today.png](landing/assets/screenshots/02-today.png) | Check-in, group, and assigned payer |
| [03-weekly-payment.png](landing/assets/screenshots/03-weekly-payment.png) | Two selected dates totaling ₹40 |
| [04-confirmed.png](landing/assets/screenshots/04-confirmed.png) | Demo payment confirmation and paid dates |
| [05-help-and-feedback.png](landing/assets/screenshots/05-help-and-feedback.png) | App FAQ and feedback form |
| [index.html](landing/index.html) | Existing landing page for reference |

Deliver the full site with its assets and working download link. Test mobile and desktop layouts, keyboard focus, help accordions, and feedback loading, success, and retry states. Keep the app download prominent on a small screen.
