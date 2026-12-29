# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Resource            ../file_keywords.resource
Resource            ../ssh/command_keywords.resource
Resource            ../ssh/connection_keywords.resource


*** Keywords ***
Get screen brightness
    [Documentation]   Get and return current brightness value
    [Arguments]       ${log_brightness}=True
    [Setup]   Switch to vm    ${GUI_VM}
    ${output}         Search nix store   brightnessctl
    ${brightness}     Run Command    ${output}/bin/brightnessctl get
    IF  ${log_brightness}    Log To Console    Brightness is ${brightness}
    # For debugging, save some logs
    Run Command       journalctl -u systemd-backlight*   rc_match=skip
    RETURN            ${brightness}
    [Teardown]   Switch to vm    ${GUI_VM}  user=${USER_LOGIN}

Set brightness
    [Documentation]   Set brightness to ${brightness_to_set}
    [Arguments]       ${brightness_to_set}
    [Setup]           Switch to vm    ${GUI_VM}
    Log               Setting brightness to ${brightness_to_set}   console=True
    ${path}           Search nix store   brightnessctl
    Run Command       ${path}/bin/brightnessctl s ${brightness_to_set}  sudo=True
    ${brightness}     Get screen brightness
    [Teardown]   Switch to vm    ${GUI_VM}  user=${USER_LOGIN}

Check the screen state
    [Documentation]     Check screen state on/off
    [Arguments]         ${state}
    [Setup]             Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    ${output}           Search nix store   wlopm
    ${output}           Run Command    WAYLAND_DISPLAY=wayland-1 ${output}/bin/wlopm
    Log                 Screen state: ${output}  console=True
    Should Contain      ${output}    ${state}
