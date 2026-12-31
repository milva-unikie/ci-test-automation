# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Documentation       Test device visibility in fleetdm

Library             ../../lib/helper_functions.py
Library             DateTime
Library             Process
Library             String
Resource            ../../resources/ssh.resource

Suite Setup         FleetDM Setup

Test Tags           fleetdm  lenovo-x1  darter-pro  lab-only


*** Test Cases ***
Check device status on FleetDM
    [Documentation]     Verify that the device gets listed in fleetdm with correct details:
    ...                 status: online
    ...                 last_restarted_at: close to the actual boot time
    [Tags]              SP-T347
    Log To Console      Verifying device online status at fleetdm
    Wait Until Keyword Succeeds  31s  10s  Check device on fleetdm
    Log To Console      FleetDM updated device status to 'online'
    # FleetDM server long update_interval (1h) causes this check to fail sometimes.
    # If update_interval gets decreased this skip could be removed
    TRY
        Wait Until Keyword Succeeds    31s    10s    Check fleetdm shows correct device start time
    EXCEPT
        Run Keyword And Ignore Error    Log Error    FleetDM boot time    FleetDM device start time check failed.
        SKIP    FleetDM device start time check failed after retries.
    END
    Log To Console      Device start time on FleetDM checked


*** Keywords ***
FleetDM Setup
    Skip If  $FLEETDM_ENROLL_SECRET=='${EMPTY}' or $FLEETDM_API_TOKEN=='${EMPTY}'  FleetDM secrets not available -> Skipping the test
    Switch to vm          ${GUI_VM}
    Run Command           mkdir -p /etc/common/ghaf/fleet                            sudo=True
    Elevate to superuser
    Write                 install -m 600 /dev/stdin /etc/common/ghaf/fleet/enroll
    Sleep                 2
    Set Log Level         NONE
    Write                 ${FLEETDM_ENROLL_SECRET}
    Set Log Level         INFO
    Write Bare            \x04
    SSHLibrary.Read
    Sleep                 2
    Run Command           systemctl restart orbit   sudo=True

Check device on fleetdm
    [Arguments]         ${expected_online}=${True}
    Set Log Level       NONE
    ${get_hosts_cmd}    Set Variable  curl https://fleetdm.vedenemo.dev/api/v1/fleet/hosts?query=${NETVM_NAME} -H "Authorization: Bearer ${FLEETDM_API_TOKEN}"
    ${output} 	        Run Process   sh    -c    ${get_hosts_cmd}    shell=true
    Set Log Level       INFO
    Log                 ${output.stdout}
    IF  ${expected_online}
        Should Match Regexp    ${output.stdout}    "status"\\s*:\\s*"online",
    ELSE
        Should Match Regexp    ${output.stdout}    "status"\\s*:\\s*"offline",
    END
    RETURN              ${output}

Check fleetdm shows correct device start time
    # FleetDM server detail_update_interval is 1h
    ${tolerance}         Set Variable    3700
    ${output}            Check device on fleetdm
    ${hosts}             Evaluate    json.loads($output.stdout)["hosts"]    json
    ${online_hosts}      Evaluate    [host for host in $hosts if host["status"] == "online"]
    Length Should Be     ${online_hosts}    1    Expected one online FleetDM host matching the device query.
    ${fleet_time}        Get Epoch Time    ${online_hosts}[0][last_restarted_at]
    ${device_time}       Get Timestamp of Last Boot
    # datetime cannot handle UTC timezone name
    ${device_time}       Replace String    ${device_time}    UTC    +00:00
    ${device_time}       Get Epoch Time    ${device_time}
    ${difference}        Evaluate    ${fleet_time} - ${device_time}
    IF  ${difference} > ${tolerance} or ${difference} < -${tolerance}
        FAIL    FleetDM last_restarted_at differs more than an hour from the actual device start time\ndifference: ${difference}
    END
