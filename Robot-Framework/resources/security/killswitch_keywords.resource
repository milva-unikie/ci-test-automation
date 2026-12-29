# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             ../../lib/output_parser.py
Resource            ../ssh/command_keywords.resource
Resource            ../ssh/connection_keywords.resource


*** Keywords ***
Set device state
    [Documentation]   Change device (cam, mic, net, bluetooth) state to ${expected_state} (blocked, unblocked)
    [Arguments]       ${expected_state}     ${device}
    [Setup]           Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    Should Be True   '${expected_state}' in ['blocked', 'unblocked']   Wrong state
    ${device_state}      Get device state   ${device}
    ${status}         Run Keyword And Return Status   Should Be Equal   ${device_state}   ${expected_state}
    IF    ${status}
        Log To Console   ${device} is already ${expected_state}
        RETURN
    END
    IF   '${expected_state}' == 'blocked'
        ${state_to_set}   Set Variable   block
    ELSE
        ${state_to_set}   Set Variable   unblock
    END
    Run Command   ghaf-kill-switch ${state_to_set} ${device}
    ${device_state}   Get device state    ${device}
    Should Be Equal   ${device_state}   ${expected_state}
    Log To Console    ${device} is ${device_state}

Set all devices state
    [Documentation]   Change all killswitch devices state to ${expected_state} (blocked, unblocked)
    [Arguments]       ${expected_state}
    [Setup]           Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    Should Be True    '${expected_state}' in ['blocked', 'unblocked']   Wrong state
    IF   '${expected_state}' == 'blocked'
        ${state_to_set}   Set Variable   block
    ELSE
        ${state_to_set}   Set Variable   unblock
    END
    Run Command       ghaf-kill-switch ${state_to_set} --all
    Log               Set all devices to ${expected_state}    console=True

Verify all devices state
    [Arguments]       ${expected_state}
    [Setup]           Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    ${output}         Run Command   ghaf-kill-switch status
    FOR    ${device}    IN    cam    mic    bluetooth    net
        ${device_state}    Get kill switch status   ${output}   ${device}
        Run Keyword And Continue On Failure
        ...    Should Be Equal    ${device_state}   ${expected_state}   ${device} is ${device_state}, expected ${expected_state}.
    END

Get device state
    [Arguments]     ${device}
    [Setup]         Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    ${output}       Run Command   ghaf-kill-switch status
    ${state}        Get kill switch status   ${output}   ${device}
    RETURN          ${state}
