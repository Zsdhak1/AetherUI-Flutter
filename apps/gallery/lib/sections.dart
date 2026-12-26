enum GallerySection {
  materials('Material lab'),
  playground('Playground'),
  studio('Theme & Motion'),
  menuMotion('Menu motion'),
  primitives('Primitives'),
  playback('Playback & controls'),
  floating('Floating actions'),
  feedback('Progress & alerts'),
  confirmations('Confirmations'),
  panels('Panels & layout'),
  dialogs('Dialogs & popovers'),
  sheets('Sheets'),
  workspace('Workspace shell'),
  pages('Pages & scrolling'),
  chrome('Window chrome'),
  mixer('Mixer & choices'),
  menus('Menus & combos'),
  projects('Data & color'),
  media('Gestures & media'),
  settings('Settings & range'),
  fields('Fields & numbers'),
  schedule('Schedule'),
  files('Shortcuts & files');

  const GallerySection(this.title);
  final String title;
}
