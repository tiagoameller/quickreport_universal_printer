# QRTest — QuickReport printing bug on RDP / TSPlus Universal Printer

Minimal Delphi 2007 project that isolates and works around a printing failure when using **QuickReport** over **RDP** with **TSPlus Universal Printer (NovaPDF)**.

## The Problem

When printing via `TQuickRep.Print`, NovaPDF reports **"temp PDF file not found"** and the print job fails silently.

### Root Cause

QuickReport's internal `.Print` path calls `DocumentProperties` / `ResetDC` to validate paper size before issuing `StartDoc`. NovaPDF reacts to `DocumentProperties` by allocating a job context and creating a temp PDF path. When `StartDoc` is then called, a **second** context is opened. TSPlus can only track one context per job — the orphaned temp file from the first context triggers the error.

### Proof

The **Raw GDI** button prints directly via `CreateDC` → `StartDoc` → `TextOut` → `EndDoc` without ever calling `DocumentProperties`. This path works every time, confirming the extra API call is the trigger.

## The Workaround

The **Print** button bypasses `TQuickRep.Print` entirely:

1. Patches the printer `DEVMODE` in-place (paper size, orientation)
2. Creates a printer DC via `CreateDC` — no `DocumentProperties` call
3. Opens a GDI job with `StartDoc`
4. Calls `TQuickRep.Prepare` to render pages into metafiles
5. Plays each page onto the raw DC with `PlayEnhMetaFile`
6. Closes with `EndDoc`

This keeps a single job context, which TSPlus/NovaPDF can track correctly.

## Buttons

| Button | What it does |
|---|---|
| **Print** | Raw GDI job + QuickReport metafile rendering (the workaround) |
| **Preview** | Standard `TQuickRep.Preview` — screen only, no printer involved |
| **Raw GDI** | Pure GDI print with no QuickReport at all (baseline test) |

## Logging

Every run writes detailed diagnostics to `%TEMP%\QRDebug.log`, including DEVMODE state, DC capabilities, and QR settings — useful for comparing behaviour across printer drivers.

## Building

Open `QRTest.dproj` in **Delphi 2007** (or compatible RAD Studio) and compile. Requires the QuickReport components that ship with Delphi.
