# Bus Connect

Flutter client for shared bus rides. Group members check in, one rider volunteers to pay, and checked-in friends reimburse that payer ₹20. The payer confirms reported UPI payments. Ride history and in-app alerts come from the backend.

## Run locally

Start the Go Bus Connect server with its MongoDB configuration and check that /ready responds. The Android emulator reaches a local server at http://10.0.2.2:8080/v1.

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/v1
```

For a deployed backend or a physical phone, pass a reachable API URL.

```powershell
flutter run --dart-define=API_BASE_URL=https://your-host/v1
```

Register a server account, then create a group or join with an invitation code. Existing local preview records are separate from backend data.

See [RIDE_API_REQUIREMENTS.md](RIDE_API_REQUIREMENTS.md) for the API contract.

## Weekly payments

Open Weekly payments from Today or History. Choose a Monday–Sunday week and
select checked-in dates with an assigned volunteer. Each date costs ₹20.
The checkout splits the total among the volunteers and marks the dates paid
after the Go API verifies capture and the transfers.

Run the emulator against the local API with `run-emulator.cmd local`. To enable
checkout, configure these values in the Go backend environment:

- `RAZORPAY_KEY_ID` and `RAZORPAY_KEY_SECRET` for a Razorpay Route merchant.
- `RAZORPAY_LINKED_ACCOUNTS` as JSON mapping Bus Connect volunteer user IDs
  to their onboarded Razorpay Route account IDs, such as
  `{"volunteer-user-id":"acc_example"}`.

The Go API uses MongoDB transactions, which require a replica set or sharded
cluster. Use Razorpay test credentials for local testing. Return to Bus Connect
after checkout to see the verified status. You can reopen the same week to
resume or check an existing checkout.

## Help and feedback

The app opens Help & feedback from sign-in or the main menu. The landing page
includes installation help, ride and payment questions, and the same feedback
topics. Both forms send `POST /v1/feedback` and show a reference after the Go
API saves the message to the MongoDB collection `connect_feedback`.

Serve the `landing/` directory on the same HTTPS origin as the Go API, with
`/v1/` routed to Go. This keeps website submissions on the same origin. Optional
reply email addresses are stored with the feedback. Review messages in the
database to respond.
