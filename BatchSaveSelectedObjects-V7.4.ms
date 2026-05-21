-- ============================================================
--  BATCH SAVE SELECTED  v7.4 (MINDFUL EDITION)
-- ============================================================

global BatchSaveSelected_Rollout
global bss_outputPath = ""
global bss_cancelFlag = false
global bss_startTime = 0

-- -- Sanitise names ------------------------------------------
fn bss_sanitise str =
(
    local illegal = #("\\","/",":","*","?","\"","<",">","|")
    local s = str
    for ch in illegal do s = substituteString s ch "_"
    s
)

-- -- Auto detect mode ---------------------------------------
fn bss_detectMode =
(
    if selection.count == 0 then return 1

    local g = 0
    for o in selection do
    (
        if isGroupHead o then g += 1
    )

    if g == selection.count then 2 else 1
)

-- -- Collect items -------------------------------------------
fn bss_collectNodes mode =
(
    local result = #()

    if mode == 1 then
    (
        for o in selection do append result o
    )
    else if mode == 2 then
    (
        for o in selection do
        (
            if isGroupHead o then append result o
        )
    )
    else if mode == 3 then
    (
        local layers = #()
        for o in selection do
        (
            if (findItem layers o.layer) == 0 then append layers o.layer
        )
        result = layers
    )

    result
)

-- -- Core export ---------------------------------------------
fn bss_doSave dest mode align progressCtrl logCtrl labelCtrl =
(
    local items = bss_collectNodes mode
    local total = items.count

    if total == 0 then
    (
        messageBox "Nothing to export."
        return false
    )

    bss_cancelFlag = false
    bss_startTime = timeStamp()
    local log = ""
    
    with redraw off 
    (
        for i = 1 to total do
        (
            if bss_cancelFlag then exit

            local item = items[i]
            local filename = ""
            local ok = false
            local errorMsg = ""

            try
            (
                local nodesToExport = #()

                if mode == 3 then
                (
                    -- LAYER MODE
                    local layer = item
                    for o in objects where (o.layer == layer) do append nodesToExport o
                    filename = bss_sanitise layer.name
                )
                else
                (
                    -- OBJECT/GROUP MODE
                    append nodesToExport item
                    
                    local childrenToCollect = #(item)
                    while childrenToCollect.count > 0 do
                    (
                        local current = childrenToCollect[1]
                        deleteItem childrenToCollect 1
                        for c in current.children do
                        (
                            append nodesToExport c
                            append childrenToCollect c
                        )
                    )
                    filename = bss_sanitise item.name
                )

                local clonedNodes = #()
                if nodesToExport.count > 0 do
                (
                    maxOps.cloneNodes nodesToExport cloneType:#copy newNodes:&clonedNodes
                    
                    local rootClones = for n in clonedNodes where n.parent == undefined or (findItem clonedNodes n.parent == 0) collect n
                    
                    for r in rootClones do
                    (
                        -- Safe, robust bounding box calculation that works natively on groups
                        local bbMin = r.min
                        local bbMax = r.max
                        local bbCenter = (bbMin + bbMax) / 2.0
                        
                        -- Center X and Y
                        local offset = [-bbCenter.x, -bbCenter.y, 0]
                        
                        -- Z alignment
                        if align then
                            offset.z = -bbMin.z
                        else
                            offset.z = -bbCenter.z
                            
                        -- Move the root node (which safely shifts all children/geometry)
                        move r offset
                    )

                    local outFile = dest + "\\" + filename + ".max"
                    
                    ok = saveNodes clonedNodes outFile quiet:true
                    
                    delete clonedNodes
                )
            )
            catch
            (
                ok = false
                errorMsg = getCurrentException()
            )

            if ok then
                log += "[OK] " + filename + "\n"
            else
                log += "[!!] FAILED: " + filename + "\n   -> " + errorMsg + "\n"

            -- Progress + ETA calculations
            local pct = (i as float / total)
            progressCtrl.value = pct * 100

            local elapsed = (timeStamp() - bss_startTime) / 1000.0
            local avg = elapsed / i
            local remain = avg * (total - i)

            local mins = (remain / 60) as integer
            local secs = (mod (remain as integer) 60) as integer

            local etaStr = ""
            if mins > 0 then
                etaStr = (mins as string + "m " + secs as string + "s")
            else
                etaStr = (secs as string + "s")

            labelCtrl.text = (i as string + "/" + total as string + "  |  ETA: " + etaStr)
            logCtrl.text = log

            windows.processPostedMessages()
        )
    )

    labelCtrl.text = "Done."
    true
)

-- -- UI -----------------------------------------------------
-- Increased height from 520 to 860 to fit the image
rollout BatchSaveSelected_Rollout "Batch Save Selected v7.4" width:420 height:860
(
    -- Image Control
    bitmap bmp_logo "" pos:[0,0] width:420 height:348

    -- Shifted Controls Down by ~350px
    groupBox grp1 "Output Folder" pos:[10,358] width:400 height:60
    edittext edt_path "" pos:[20,378] width:280 readOnly:true
    button btn_browse "Browse" pos:[310,376] width:80

    groupBox grp2 "Mode" pos:[10,428] width:400 height:60
    radioButtons rdo_mode labels:#("Attached Objects Only","Groups Only","By Layer") pos:[20,448] columns:3 default:1

    checkbox chk_pivot "Align pivot to floor" pos:[20,498]
    checkbox chk_open "Open folder when done" pos:[200,498]

    progressBar prg pos:[20,528] width:360 height:20
    label lbl_status "Ready" pos:[20,553] width:360

    edittext edt_log "" pos:[20,578] width:360 height:200 readOnly:true multiLine:true

    button btn_save "SAVE" pos:[20,798] width:180 height:40
    button btn_cancel "CANCEL" pos:[210,798] width:170 height:40

    fn updateModeUI =
    (
        rdo_mode.state = bss_detectMode()
    )

    on BatchSaveSelected_Rollout open do
    (
        -- Dynamically load the image if it exists in the same folder as the script
        try (
            local scriptPath = getFilenamePath (getThisScriptFilename())
            local imgPath = scriptPath + "BatchSaveLogo.jpg"
            if doesFileExist imgPath then
            (
                bmp_logo.bitmap = openBitmap imgPath
            )
        ) catch()

        callbacks.addScript #selectionSetChanged "BatchSaveSelected_Rollout.updateModeUI()" id:#bss_sel_callback
    )

    on BatchSaveSelected_Rollout close do
    (
        callbacks.removeScripts id:#bss_sel_callback
    )

    on btn_browse pressed do
    (
        local p = getSavePath caption:"Select Output Folder"
        if p != undefined then
        (
            bss_outputPath = p
            edt_path.text = p
        )
    )

    on btn_cancel pressed do
    (
        bss_cancelFlag = true
    )

    on btn_save pressed do
    (
        if bss_outputPath == "" then
        (
            messageBox "Please choose an output folder first."
            return()
        )

        local mode = rdo_mode.state

        bss_doSave bss_outputPath mode chk_pivot.checked prg edt_log lbl_status

        if chk_open.checked then
        (
            shellLaunch "explorer.exe" bss_outputPath
        )
    )
)

try (destroyDialog BatchSaveSelected_Rollout) catch()
createDialog BatchSaveSelected_Rollout