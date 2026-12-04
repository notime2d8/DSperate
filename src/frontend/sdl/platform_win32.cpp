// SPDX-License-Identifier: GPL-3.0-or-later
#include "display_disp.h"
#include "lid.h"
#include "mic_alsa.h"
#include "video/presenter.h"

namespace ds::sdl {

// Windows presents through SDL. These hooks are used by the platform-neutral
// display layout and overlay code when a Linux display-engine sink is active.
void DispOut::close() {}
void DispOut::set_canvas(int, int) {}
void DispOut::set_view(int, int, int, int, int, bool) {}
void DispOut::set_view_cell(int, int) {}
void DispOut::set_divisor(int) {}
double DispOut::fit_scale() const { return 1.0; }
bool DispOut::overlay(u32*&, int&, int&, int&) { return false; }
void DispOut::overlay_changed(bool) {}
void DispOut::present(const u32* const[VIEWS]) {}

std::unique_ptr<FramePresenter> open_vk_import_presenter(ScanoutOut&, std::string*) {
  return nullptr;
}

void Lid::open() {}
void Lid::close() {}
bool Lid::poll(bool&) { return false; }

// Returning false selects the existing SDL capture path.
bool MicAlsa::open(u32, const char*) { return false; }
void MicAlsa::close() {}
void MicAlsa::capture(std::vector<s16>&) {}

} // namespace ds::sdl
