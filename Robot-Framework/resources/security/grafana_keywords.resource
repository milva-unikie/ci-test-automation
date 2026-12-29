# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             Collections
Library             Process
Library             String


*** Keywords ***
Check VM Log on Grafana
    [Documentation]  Check that specific log entry (log line contains) from a VM is available in Grafana
    ...              If expected=nofail, test will not fail in any case but just return the status
    ...              If expected is True or False, test will compare expected and actual result and Fail if not equal
    [Arguments]      ${id}   ${vm}  ${since}=10m  ${expected}=nofail  ${log_entry}=${EMPTY}
    IF  $log_entry == '${EMPTY}'
        ${query}      Set Variable    {machine="${id}", host="${vm}"}
    ELSE
        ${query}      Set Variable    {machine="${id}", host="${vm}"} |= `${log_entry}`
    END
    ${out}         Run Grafana Query    ${query}    ${since}
    Log            ${out}
    ${out}         Strip String    ${out}
    ${lines}       Get Line Count    ${out}
    ${status}      Run Keyword And Return Status   Should Be True   ${lines} > 0   ${vm} query does not contain logs
    IF  $expected != 'nofail' and $expected != $status
        FAIL    Logs check status is ${status}, but expected ${expected}
    END
    RETURN         ${status}

Get logs by key words
    [Documentation]    Search and get logs from Grafana
    ...                *Args*'\n:
    ...                - word - key word to find in log line
    ...                - period - sets a period of time for searching to limit lines, 1 day by default
    ...                - hide_found_data - replace found pattern with a placeholder to hid it robot logs in case of sensitive data
    [Arguments]      ${word}   ${period}=1d   ${hide_found_data}=${True}
    Set Log Level    NONE
    ${query}         Set Variable    {machine="${device_id}"} |= `${word}`
    ${logs}          Run Grafana Query    ${query}    ${period}    hide_found_data=${hide_found_data}    sensitive_word=${word}
    ${logs}          Strip String    ${logs}
    ${length}        Get Line Count   ${logs}
    ${status}        Run Keyword And Return Status  Should Be True  ${length} > 0   Logs do not contain searched word
    Log              ${logs}
    RETURN           ${status}    ${logs}

Run Grafana Query
    [Arguments]      ${query}    ${since}    ${hide_found_data}=${False}    ${sensitive_word}=${EMPTY}
    Set Log Level    NONE
    ${stdout}    ${rc}    Run Raw Grafana Query    ${query}    ${since}
    IF    ${hide_found_data} and '${sensitive_word}' != '${EMPTY}'
        ${stdout}        Replace String    string=${stdout}    search_for=${sensitive_word}    replace_with=<***HIDDEN_SENSITIVE_DATA***>
    END
    Should Be Equal As Integers    ${rc}    0    Grafana/Loki query failed (exit code ${rc})
    ${stdout}        Filter Grafana Query Output    ${stdout}
    Set Log Level    INFO
    RETURN           ${stdout}

Run Raw Grafana Query
    [Documentation]    With redact=False, callers must keep logging disabled while handling returned logs
    [Arguments]      ${query}    ${since}=${EMPTY}    ${limit}=100    ${start}=${EMPTY}    ${end}=${EMPTY}
    ...              ${redact}=${True}    ${output}=default
    ${previous_log_level}    Set Log Level    NONE
    TRY
        IF    $start or $end
            @{time_range}    Create List    --from    ${start}    --to    ${end}
        ELSE
            @{time_range}    Create List    --since    ${since}
        END
        ${result}    Run Process    logcli    query    --addr    ${GRAFANA_LOGS}    --username    ${LOKI_QUERY_LOGIN}
        ...          @{time_range}    --limit    ${limit}    --output    ${output}    ${query}
        ...          env:LOKI_PASSWORD=${LOKI_QUERY_PASS}
        ${stdout}    Set Variable    ${result.stdout}
        IF    ${redact}
            ${stdout}    Replace String    string=${stdout}    search_for=${LOKI_QUERY_LOGIN}
            ...          replace_with=<***HIDDEN_LOKI_CREDENTIAL***>
            ${stdout}    Replace String    string=${stdout}    search_for=${LOKI_QUERY_PASS}
            ...          replace_with=<***HIDDEN_LOKI_CREDENTIAL***>
        END
    EXCEPT
        FAIL    Grafana/Loki query failed; details hidden to protect credentials.
    FINALLY
        Set Log Level    ${previous_log_level}
    END
    RETURN           ${stdout}    ${result.rc}

Skip If Grafana Unreachable
    [Arguments]      ${since}=5m
    ${previous_log_level}    Set Log Level    NONE
    ${stdout}    ${rc}    Run Raw Grafana Query    {machine="${device_id}"}   ${since}
    Skip If    $rc != 0    Grafana/Loki unreachable (query exit code ${rc})
    Log To Console   Checked that Grafana server is available
    [Teardown]    Set Log Level    ${previous_log_level}

Filter Grafana Query Output
    [Arguments]      ${output}
    ${lines}         Split To Lines    ${output}
    @{filtered}      Create List
    FOR    ${line}    IN    @{lines}
        ${line}      Strip String    ${line}
        IF    '$line' == ''
            CONTINUE
        END
        ${is_query_line}    Run Keyword And Return Status    Should Contain    ${line}    /loki/api/v1/
        IF    not ${is_query_line}
            Append To List    ${filtered}    ${line}
        END
    END
    ${cleaned}       Catenate    SEPARATOR=\n    @{filtered}
    RETURN           ${cleaned}
