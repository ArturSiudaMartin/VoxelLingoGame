/// Where the app looks for new builds: a public GitHub repository that holds
/// nothing but releases. The app's own repository is private, and reading it
/// would mean shipping a token inside the APK, so releases are published to
/// this one instead. Change it here if the releases move.
const releasesRepository = 'ArturSiudaMartin/voxel_lingo-releases';
