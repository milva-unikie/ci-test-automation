# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             String
Resource            ../ssh/command_keywords.resource
Resource            ../ssh/connection_keywords.resource


*** Keywords ***
Is process running
    [Arguments]    ${process_name}
    ${running}   Run Keyword And Return Status   Run Command    pgrep -f "${process_name}" -a
    RETURN   ${running}

Check that process is running
    [Arguments]      ${process_name}
    ${is_running}    Is process running   ${process_name}
    IF    ${is_running}
        Log    Process ${process_name} is running    console=True
    ELSE
        Run Command   ps aux   # For debugging
        FAIL   Process ${process_name} is not running
    END

Check that process is not running
    [Arguments]          ${process_name}   ${error_message}=still running
    ${is_running}        Is process running   ${process_name}
    IF    not ${is_running}
        Log    Process ${process_name} is not running    console=True
    ELSE
        Run Command   ps aux   # For debugging
        FAIL   Process ${process_name} is ${error_message}
    END

Log blocked process diagnostics
    [Documentation]    Log kernel stacks for D-state processes and recent kernel messages.
    [Setup]            Switch to vm    ${GUI_VM}
    ${blocked_pids}    Run Command    ps -eo pid=,stat= | awk '$2 ~ /^D/ {print $1}'    rc_match=skip
    IF    not $blocked_pids
        Log    No D-state processes found
    ELSE
        @{pids}    Split String    ${blocked_pids}
        FOR    ${pid}    IN    @{pids}
            Log    Kernel stack for D-state process ${pid}
            Run Command    cat /proc/${pid}/stack    sudo=True    rc_match=skip    timeout=10
        END
    END
    Run Command    journalctl -k -b --no-pager -o short-precise    sudo=True    rc_match=skip    timeout=15
    [Teardown]     Switch to vm    ${GUI_VM}    user=${USER_LOGIN}

Kill process by name
    [Arguments]   ${process_name}   ${sudo}=True   ${require_exists}=${True}   ${signal}=TERM   ${fallback_signal}=KILL
    IF    ${require_exists}   Check that process is running   ${process_name}
    Log   Killing process ${process_name} with signal ${signal} (fallback: ${fallback_signal})   console=True
    # A = ignore pkill process (ancestor), e = display what is killed, f = use full process name to kill
    Run Command    pkill -${signal} -Aef "${process_name}"  sudo=${sudo}  return=rc  rc_match=skip  timeout=15
    ${stopped}   Run Keyword And Return Status   Wait Until Keyword Succeeds   5x   1s   Check that process is not running   ${process_name}
    IF  not ${stopped}
        Log   Process ${process_name} still running after signal ${signal}, retrying with ${fallback_signal}   console=True
        Run Command    pkill -${fallback_signal} -Aef "${process_name}"  sudo=${sudo}  return=rc  rc_match=skip  timeout=15
        ${stopped}   Run Keyword And Return Status   Wait Until Keyword Succeeds   5x   1s   Check that process is not running   ${process_name}
    END
    IF    not ${stopped}    Run Keyword And Ignore Error    Log blocked process diagnostics
    Should Be True   ${stopped}   Process ${process_name} is still running after ${signal} and ${fallback_signal}
