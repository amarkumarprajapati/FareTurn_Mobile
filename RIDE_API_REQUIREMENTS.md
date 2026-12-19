# Bus Connect API requirements

Flutter uses these endpoints for the shared group ride flow. The server owns group membership, attendance, payments, and notifications. Local preview data is separate from server accounts and is not uploaded.

Use an HTTPS API under /v1 for deployment. The Android emulator defaults to http://10.0.2.2:8080/v1, and other platforms default to http://127.0.0.1:8080/v1. Override the URL with --dart-define=API_BASE_URL=https://your-host/v1. On a physical phone, use a server address the phone can reach. Authenticated endpoints require a bearer access token. Derive the user from that token. Use stable IDs for users, groups, rides, and payments. Return structured errors with a code and a user-facing message.

## Accounts

| Method and path | Purpose |
| --- | --- |
| POST /auth/register | Create an account from a name, mobile number, and password. Normalize the number and enforce uniqueness. |
| POST /auth/login | Sign in with a mobile number and password. Return access and refresh tokens. |
| POST /auth/refresh | Refresh the session. |
| POST /auth/logout | Revoke the refresh session. |
| GET /me | Return the signed-in profile. |

Use one login for all riders. Registration does not send SMS or use OTP. The Android phone-number picker only fills the form, so a registered number is not proof of SIM ownership. Use expiring group invitations to control access and hash passwords on the server. Payer is a per-ride role.

## Groups

| Method and path | Purpose |
| --- | --- |
| POST /groups | Create a named group. The creator becomes its owner. |
| GET /groups | List the groups the caller belongs to and their roles. |
| GET /groups/{groupId} | Return the group name, caller's role, and ride time zone. |
| GET /groups/{groupId}/members | Let the owner manage the member list. Group membership is separate from attendance. |
| POST /groups/{groupId}/invitations | Let the owner invite a friend using an expiring invite code or link. |
| POST /groups/join | Redeem an invitation and add the signed-in user to the group. |

## Rides and attendance

| Method and path | Purpose |
| --- | --- |
| GET /groups/{groupId}/rides/today | Return today's ride status, assigned payer, per-rider fare, and permitted attendance/payment data. Return an empty ride state if no ride exists yet. |
| GET /groups/{groupId}/rides?from=YYYY-MM-DD&to=YYYY-MM-DD&cursor=… | List authorized ride history, newest first. Set both dates to the same value for a calendar lookup. |
| GET /rides/{rideId} | Return the detailed, role-filtered view for a single ride. |
| PUT /groups/{groupId}/rides/{date}/attendance/me | Check in or undo check-in using a checkedIn boolean. Create the day's ride if needed. Reject undo once payment is reported or confirmed, or if the rider is the designated payer. |
| POST /groups/{groupId}/rides/{date}/payer/claim | Assign one group member as payer and check them in. Create the day's ride if needed. Conflicting claims return 409. |
| PUT /rides/{rideId}/payer/upi | Let that day's payer set their receiving UPI ID. Return it only to the payer and checked-in riders who need to pay them. |

The date uses the group's time zone. Enforce one ride per group and date and one payer per ride. Only that day's payer can see the full checked-in roster and ride-wide totals. Other riders receive the payer's name and their own check-in and payment status. Apply the same rules to historical rides.

## Payment tracking

| Method and path | Purpose |
| --- | --- |
| POST /rides/{rideId}/payments | Let a checked-in rider report an external ₹20 payment. Accept an optional UPI transaction reference, create or return the rider's existing report, and notify the payer after saving. |
| POST /payments/{paymentId}/confirm | Let the assigned payer confirm receipt after checking their UPI app. Update the totals and notify the rider. |

The Pay now button opens a UPI app on Android using the ride's receiving UPI ID, payer name, amount, and a payment reference. Opening the app does not change the payment status. Track pending, reported, and confirmed separately. Prevent duplicate reports and confirmations for the same rider and ride.

Calculate amounts on the server in paise. The fare is 2,000 paise per checked-in rider. Total fare includes the payer's share. Reimbursement due excludes that share. Collected includes confirmed reimbursements only. Outstanding is reimbursement due minus collected. The payer confirms receipt manually. The backend does not use a payment gateway or automatic payment verification.

## In-app alerts

| Method and path | Purpose |
| --- | --- |
| GET /notifications?cursor=… | Return the caller's alerts and unread count. |
| PATCH /notifications/{notificationId} | Mark an alert read. |
| POST /notifications/read-all | Mark the caller's alerts read. |

Notify the payer when a rider reports payment and notify the rider when payment is confirmed. Optionally notify group members when someone claims the payer role. Persist inbox alerts and avoid duplicates when requests retry. The app polls the inbox every 20 seconds while open and supports paging for older alerts. No external push provider is required.

