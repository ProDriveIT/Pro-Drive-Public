# Taskbar Layout XML - What It Does

## Important Distinction

**Taskbar vs Start Menu:**
- **Taskbar** = The bar at the bottom of the screen with pinned app icons
- **Start Menu** = The menu that opens when you click the Start button (with tiles/groups)

## What This XML File Does

This XML file **ONLY configures the TASKBAR** (not the Start menu).

The XML uses:
- `<CustomTaskbarLayoutCollection>` - This is for **taskbar only**
- `<taskbar:TaskbarPinList>` - Pins apps to the **taskbar**

It does **NOT** include:
- `<DefaultLayoutOverride>` - This would configure Start menu tiles
- `<StartLayoutCollection>` - This would configure Start menu layout

## Apps Pinned to Taskbar (in order)

Based on your `StandardLayout.json`, these **14 apps** will be pinned to the **taskbar**:

### Desktop Applications (6):
1. **Microsoft Edge** - `%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk`
2. **Word** - `%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\Word.lnk`
3. **Excel** - `%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\Excel.lnk`
4. **PowerPoint** - `%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\PowerPoint.lnk`
5. **OneNote** - `%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\OneNote.lnk`
6. **File Explorer** - `%APPDATA%\Microsoft\Windows\Start Menu\Programs\File Explorer.lnk`

### UWP/Packaged Applications (8):
7. **Outlook** - `Microsoft.OutlookForWindows_8wekyb3d8bbwe!Microsoft.OutlookforWindows`
8. **Microsoft Store** - `Microsoft.WindowsStore_8wekyb3d8bbwe!App`
9. **Photos** - `Microsoft.Windows.Photos_8wekyb3d8bbwe!App`
10. **Settings** - `windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel`
11. **Calculator** - `Microsoft.WindowsCalculator_8wekyb3d8bbwe!App`
12. **Notepad** - `Microsoft.WindowsNotepad_8wekyb3d8bbwe!App`
13. **Paint** - `Microsoft.Paint_8wekyb3d8bbwe!App`
14. **Snipping Tool** - `Microsoft.ScreenSketch_8wekyb3d8bbwe!App`

## What This Does NOT Do

- ❌ Does NOT configure Start menu tiles/layout
- ❌ Does NOT pin apps to Start menu
- ❌ Does NOT organize Start menu groups

## If You Want Start Menu Configuration Too

If you also want to configure the Start menu layout, you would need to add a `<DefaultLayoutOverride>` section to the XML. However, your `StandardLayout.json` appears to be designed for taskbar pinning only (based on the `pinnedList` structure).

## Summary

**This XML file pins 14 apps to the TASKBAR only.** Users will see these apps as icons in the taskbar at the bottom of their screen, in the order listed above.

