# Japanese Learning App

## Overview
The Japanese Learning App is a Flutter-based mobile application designed to help users learn Japanese through interactive video content. The app allows users to watch videos from platforms like YouTube, displaying real-time subtitles and enabling vocabulary extraction for study purposes.

## Features
- **Interactive Subtitles**: Users can tap on words in the subtitles to get definitions and save them to their vocabulary list.
- **Vocabulary Management**: Users can save and review vocabulary words, complete with meanings and example sentences.
- **Study Tools**: The app provides flashcards and study statistics to help users track their learning progress.
- **Video Playback**: Integrated video player that supports subtitle display and interaction.

## Project Structure
The project is organized into several directories:

- **lib/**: Contains the main application code.
  - **screens/**: Contains the different screens of the app (home, video player, vocabulary, study).
  - **widgets/**: Contains reusable UI components.
  - **models/**: Contains data models for subtitles, words, and vocabulary cards.
  - **services/**: Contains services for handling subtitles, vocabulary, YouTube API interactions, and dictionary lookups.
  - **utils/**: Contains utility functions for parsing Japanese text and subtitles.
  - **database/**: Contains the database management for vocabulary storage.

- **assets/**: Contains external resources like dictionaries.

- **test/**: Contains unit and widget tests for the application.

## Getting Started

### Prerequisites
- Flutter SDK installed on your machine.
- An IDE such as Android Studio or Visual Studio Code.

### Installation
1. Clone the repository:
   ```
   git clone <repository-url>
   ```
2. Navigate to the project directory:
   ```
   cd japanese-learning-app
   ```
3. Install dependencies:
   ```
   flutter pub get
   ```
4. Run the application:
   ```
   flutter run
   ```

## Usage
- Launch the app and navigate to the home screen.
- Select a video to watch and interact with the subtitles.
- Tap on any word to view its definition and save it to your vocabulary list.
- Access the vocabulary screen to review saved words and study using flashcards.

## Contributing
Contributions are welcome! Please open an issue or submit a pull request for any enhancements or bug fixes.

## License
This project is licensed under the MIT License. See the LICENSE file for details.