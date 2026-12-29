# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             ../../lib/TimeLibrary.py
Library             DateTime
Resource            ../ssh/command_keywords.resource
Resource            ../ssh/connection_keywords.resource
Resource            service_keywords.resource


*** Keywords ***
Wait
    [Arguments]       ${sec}  ${silently}=${True}  ${log_interval}=5
    ${time}           Get Time
    Log               ${time}: waiting for ${sec} sec    console=True
    IF  ${silently}
        Sleep         ${sec}
    ELSE
        ${steps}        Evaluate    int(${sec}) // ${log_interval}
        ${remainder}    Evaluate    float(${sec}) % float(${log_interval})
        FOR    ${i}    IN RANGE    ${steps}
            Sleep           ${log_interval}
            ${elapsed_s}    Evaluate    (${i} + 1) * ${log_interval}
            Log             ${elapsed_s}    console=True
        END
        IF  ${remainder} > 0
            Sleep    ${remainder}
        END
    END

Get current timestamp
    ${current_time}   DateTime.Get Current Date  UTC  exclude_millis=yes
    RETURN            ${current_time}

Set timestamp
    [Arguments]          ${timestamp_variable_name}
    ${current_time}      Get current timestamp
    Set Global Variable  ${${timestamp_variable_name}}    ${current_time}
    Log                  Setting timestamp ${timestamp_variable_name}: ${${timestamp_variable_name}}    console=True

Get timezone
    [Documentation]   Get and return current timezone
    [Setup]       Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    ${output}  Run Command    file /etc/localtime
    ${timezone}   Extract timezone   ${output}
    IF    '${timezone}' == 'None'
        # If timezone has not yet been set it is UTC by default
        RETURN   UTC
    ELSE
        RETURN   ${timezone}
    END

Set timezone
    [Documentation]   Set timezone to ${timezone_to_set}
    [Arguments]       ${timezone_to_set}
    ${timezone}       Get timezone
    IF   '${timezone_to_set}' == '${timezone}'   RETURN
    Switch to vm      ${GUI_VM}  user=${USER_LOGIN}
    Run Command       givc-cli set-timezone ${timezone_to_set}
    Wait Until Keyword Succeeds  10s  1s   Verify timezone   ${timezone_to_set}
    Log               Timezone is ${timezone_to_set}  console=True
    # For debugging
    Run Command       timedatectl -a

Verify timezone
    [Arguments]       ${expected_timezone}
    ${timezone}       Get timezone
    Should Be Equal   ${expected_timezone}  ${timezone}    Timezone is ${timezone}, expected ${expected_timezone}

Stop Timesync Daemon
    [Arguments]            ${service_name}=systemd-timesyncd.service
    Run Command            systemctl stop ${service_name}    sudo=True
    Verify Service Status  service=${service_name}    expected_state=inactive    expected_substate=dead

Start Timesync Daemon
    [Arguments]            ${service_name}=systemd-timesyncd.service
    Run Command            systemctl start ${service_name}    sudo=True
    Verify Service Status  service=${service_name}    expected_state=active    expected_substate=running
    Run Command            timedatectl -a

Set System Time
    [Arguments]         ${time}    ${rc_match}=equal
    ${original_time}    Get Time    epoch
    Set Test Variable   ${original_time}    ${original_time}
    Run Command         date -s '${time}'    sudo=True    rc_match=${rc_match}
    Run Command         timedatectl -a    rc_match=${rc_match}

Set System Time Offset
    [Arguments]         ${offset_seconds}
    ${current_epoch}    Get Time    epoch
    ${target_epoch}     Evaluate    int(${current_epoch}) + int(${offset_seconds})
    Set System Time     @${target_epoch}
    Check System Time Offset    ${offset_seconds}

Restore System Time
    ${restore_epoch}    Get Time    epoch
    Set System Time     @${restore_epoch}

Restore System Time In VMs
    [Arguments]         @{vms}
    FOR    ${vm}    IN    @{vms}
        TRY
            Switch To Vm    ${vm}
            ${service_name}    Set Variable If
            ...    '${vm}' == '${NET_VM}'    chronyd.service    systemd-timesyncd.service
            Restore System Time
            Run Command    systemctl start ${service_name}    sudo=True    rc_match=skip
        EXCEPT    AS    ${error}
            Log    Failed to restore time in ${vm}: ${error}    console=True
        END
    END

Check System Time Offset
    [Documentation]     Check the current VM clock against the test controller clock
    [Arguments]         ${expected_offset_seconds}    ${tolerance_seconds}=30
    ${remote_epoch}     Run Command    date +%s
    ${controller_epoch}  Get Time    epoch
    ${actual_offset}    Evaluate    int(${remote_epoch}) - int(${controller_epoch})
    ${offset_delta}     Evaluate    abs(int(${actual_offset}) - int(${expected_offset_seconds}))
    Should Be True      ${offset_delta} <= ${tolerance_seconds}
    ...                 Clock offset ${actual_offset}s, expected ${expected_offset_seconds}s (+/-${tolerance_seconds}s)
    RETURN              ${actual_offset}
