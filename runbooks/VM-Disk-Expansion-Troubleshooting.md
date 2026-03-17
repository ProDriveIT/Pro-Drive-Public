[[VM-Disk-Expansion-Runbook]]
# VM Disk Expansion Troubleshooting

## Issue: Cannot Expand Disk While VM is Running

### Common Causes

#### 1. Checkpoints/Snapshots Present
**Most common cause for SQL servers**

**Check:**
- Hyper-V Manager → Select VM → Look for "Checkpoints" section
- If checkpoints exist, they prevent disk expansion

**Solution:**
- Review why checkpoints exist (backup? testing?)
- If safe to remove: Merge or delete checkpoints
- Then retry expansion

**⚠️ Warning:** Don't delete checkpoints without understanding their purpose!

---

#### 2. SQL Server Database Files Locking Disk
**SQL Server may have database files open, preventing VHDX expansion**

**Check (on the SQL server):**
- Open SQL Server Management Studio
- Check if databases are actively in use
- Look for long-running transactions

**Solution:**
- Option A: Shut down SQL Server services temporarily
  - Stop SQL Server service
  - Expand disk
  - Start SQL Server service
- Option B: Shut down the VM (safest)
  - Shut down VM gracefully
  - Expand disk
  - Start VM

---

#### 3. Heavy I/O Activity
**Active SQL operations can temporarily block expansion**

**Check:**
- Task Manager → Performance → Disk
- Check for high disk activity

**Solution:**
- Wait for I/O to settle
- Or shut down VM for expansion

---

#### 4. Integration Services Issue
**Hyper-V Integration Services might not be working properly**

**Check:**
- VM Settings → Management → Integration Services
- Ensure "Guest services" is enabled

**Solution:**
- Enable Integration Services if disabled
- May require VM restart

---

## Recommended Approach for SQL Servers

**Safest method:**
1. **Shut down the VM gracefully** (not force shutdown)
2. **Expand the VHDX** in Hyper-V Manager
3. **Start the VM**
4. **Extend the volume** inside Windows (Disk Management)

**Why shut down for SQL?**
- SQL Server databases can be sensitive to disk changes
- Ensures no database corruption risk
- Guarantees expansion will work
- Only adds ~5 minutes to the process

---

## Quick Checklist

- [ ] Check for checkpoints/snapshots
- [ ] Verify Integration Services enabled
- [ ] Check SQL Server activity level
- [ ] Consider shutting down VM (recommended for SQL)
- [ ] Verify disk is VHDX (not pass-through)
- [ ] Confirm host has free space

---

## Notes

- **DC servers** (JOLONDDC01) can often expand while running (less disk locking)
- **SQL servers** (JOLONDSQL02) often need shutdown due to database file locks
- When in doubt, **shut down the VM** - it's the safest approach

---

**Related:** [[VM-Disk-Expansion-Runbook]]
