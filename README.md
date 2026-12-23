# CampusMate

> Your semester. In focus.

CampusMate is a role-based university management app built with Flutter and Firebase. It brings courses, attendance, assignments, quizzes, exams, timetables and GPA tracking into one place.

**Live demo:** https://campusmate-45941.web.app

## Features

### Student
- Dashboard with upcoming deadlines
- Personal courses, attendance, assignments and timetable
- GPA / CGPA calculator
- Join university courses with a code
- Hand in work by sharing a Google Drive, Dropbox or OneDrive link
- Exam schedule, notifications, and light/dark theme
- Assignment reminders (Android and iOS)

### Teacher
- Announcements and assignments
- Attendance marking
- Quizzes, grading weights, marks and course totals

### University Admin
- Manage departments, courses, exams and users
- Invite teachers by email

### Super Admin
- Create and manage universities
- View platform statistics

## Tech Stack

- **Flutter** (Dart)
- **Firebase Authentication** and **Cloud Firestore**
- **Riverpod** for state management
- **go_router** for navigation
- **flutter_local_notifications** for reminders

## Project Structure

```
lib/
├── app/         # Routing
├── core/        # Theme, constants, utilities, shared widgets
├── data/        # Models and repositories
├── features/    # Screens, grouped by feature and role
├── services/    # Firebase and notification services
└── main.dart
firestore.rules  # Firestore security rules
```

## Getting Started

### Prerequisites
- Flutter SDK
- Node.js and the Firebase CLI
- A Firebase project

### Setup

1. Clone the repository:
   ```bash
   git clone https://github.com/usmanhaider09/campusmate.git
   cd campusmate
   flutter pub get
   ```
2. In the Firebase console, enable **Email/Password** sign-in and create a **Firestore** database.
3. Connect the app to your own Firebase project:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
4. Publish the security rules: paste `firestore.rules` into **Firestore → Rules** in the console and click **Publish**.
5. Run the app:
   ```bash
   flutter run
   ```

### First Super Admin

Sign-up creates student accounts only, and it needs an existing university. For a brand new Firebase project:

1. In Firestore, add a document to the `universities` collection with `name` (string), `emailDomain` (string, without `@`) and `isActive` (boolean, `true`).
2. Sign up in the app with an email address on that domain and verify it.
3. In the `users` collection, change that account's `role` field to `superAdmin`, then sign in again.

### Configuration

App settings are in `lib/core/constants/app_config.dart`. When `enforceUniversityEmailDomain` is `true`, students must sign up with their university email address.

## Contributing

1. Create a branch: `git checkout -b feature/your-feature`
2. Commit your changes
3. Push the branch and open a Pull Request

## Authors

- **Usman Haider**: [GitHub](https://github.com/usmanhaider09)
- **Mavid Akbar**: [GitHub](https://github.com/mavid-afr)