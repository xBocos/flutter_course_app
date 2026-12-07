## Next Poll App
A powerful and user-friendly Flutter app that lets users create, vote, and discover location-based polls. The app supports offline access, real-time syncing with Firebase, monetization via Stripe/PayPal, and Google Maps integration to view nearby polls within 5 meters.

# Features
* Create & Vote on Polls
  * Users can create their own polls with options and images.
  * Vote on polls published by others in the community.
* Location-Based Discovery
  * Users can set a location using Google Maps.
  * Polls are visible only to users within a 5-meter radius.
* Offline Support with Sync
  * All CRUD operations are supported offline using Sqflite.
  * Once the internet is available, data is automatically synced to Firebase.
* Monetization
  * Free Tier: Create up to 3 polls.
  * Pro Subscription:
    * $20/month or $200/year.
    * Unlimited polls.
  * Payments handled via Stripe or PayPal.

# Setup Guide
1. Prerequisites
* Flutter version 3.16.2
* Firebase project with Firestore & Storage enabled
* Stripe/PayPal developer account
* Google Maps API Key
* Android/iOS device or emulator

2. Clone the Repository
git clone https://github.com/VIRGO96/next_poll_advance

3. Install Dependencies
flutter pub get

4. Configure API Keys
Firebase: Add google-services.json (Android) and GoogleService-Info.plist (iOS) in respective folders.
Google Maps: Add your Maps API key to AndroidManifest.xml and AppDelegate.swift.
Stripe/PayPal: Configure your keys in a secure environment or backend.

5. Run the App
flutter run

# Usage
* Sign Up / Log In using Firebase Authentication.
* Create Polls:
  * Add a title, options, and optional images.
  * Set a location via an interactive Google Map.
* Discover Polls:
  * View and vote on polls nearby (within 5 meters).
* Offline Mode:
  * Create or update polls even when offline.
  * Automatically syncs to Firebase when the connection is restored.
* Manage Subscription:
  * Access premium features via Stripe or PayPal.
  * Track usage (poll count) and upgrade seamlessly.

# Tech Stack
* Flutter with Provider for state management
* Firebase Firestore & Storage
* Sqflite for offline storage
* Shared Preferences for sync tracking
* Google Maps API
* Stripe & PayPal SDKs for monetization

# License
This project is licensed under the MIT License. See the LICENSE file for details.

# Contributions
Feel free to open issues or pull requests! Contributions are always welcome.