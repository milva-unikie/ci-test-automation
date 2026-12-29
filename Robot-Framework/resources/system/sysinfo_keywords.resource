# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             ../../lib/output_parser.py
Resource            ../ssh/command_keywords.resource
Resource            ../ssh/connection_keywords.resource


*** Keywords ***
Get Ghaf Version
    [Documentation]    Get version of Ghaf system
    ${output}   Run Command   ghaf-version
    Log To Console    ghaf-version: ${output}
    RETURN    ${output}

Get Actual Device ID
    ${hostname}    Run Command   hostname
    ${dir}         Set Variable If   '${HOST}' in '${hostname}'   persist   etc
    ${device_id}   Run Command       cat /${dir}/common/device-id
    Log            Actual Device ID: ${device_id}    console=True
    RETURN         ${device_id}

Get Timestamp of Last Boot
    Switch to vm        ${HOST}
    ${last_boot}        Run Command  journalctl --list-boots | tail -n1 | awk '{print $4,$5,$6}'
    RETURN              ${last_boot}

Get Time Since Last Boot
    Switch to vm        ${HOST}
    ${output}           Run Command    cat /proc/uptime | cut -d. -f1
    RETURN              ${output}

Get Backing Disk For Mountpoint
    [Documentation]    Resolve the physical disk backing the given mountpoint.
    [Arguments]        ${mountpoint}
    Run Command        lsblk    # For debugging
    ${device}          Run Command    findmnt -no SOURCE ${mountpoint}
    ${disk_info}       Run Command    lsblk --json -s -o NAME,TYPE ${device}
    ${disk}            Get Backing Disk From Lsblk    ${disk_info}
    RETURN             ${disk}
