# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             Collections
Library             String
Resource            ../ssh/command_keywords.resource
Resource            ../ssh/connection_keywords.resource
Resource            service_keywords.resource


*** Variables ***
${ROBOT_SUDOERS_BOOT_ID}     ${EMPTY}


*** Keywords ***
Get VM list
    [Arguments]    ${with_host}=False
    Switch to vm    ${HOST}
    ${output}       Run Command    ls /var/lib/microvms/
    @{vm_list}      Split String       ${output}
    Should Not Be Empty     ${vm_list}   VM list is empty
    IF    ${with_host}    Append To List   ${vm_list}   ${HOST}

    # Ephemeral and runtime VMs do not boot automatically, they can only be tested once booted
    FOR    ${vm}    IN    @{vm_list}
        IF    "ephem" in $vm or "rtapp" in $vm
            Remove Values From List    ${vm_list}    ${vm}
        END
    END

    RETURN    @{vm_list}

Restart VM
    [Documentation]         Start or restart a VM service and verify it is running.
    ...                     Reinstall Robot sudoers after the VM is back by default.
    ...                     Pass `${restore_sudoers}=False` only if you will re-enable sudoers yourself afterward.
    [Arguments]             ${vm}    ${start_only}=False    ${restore_sudoers}=True
    [Setup]                 Switch to vm   ${HOST}
    Log                     Going to start ${vm}    console=True
    ${start_commnad}        Set Variable If   ${start_only}   start   restart
    Run Command             systemctl ${start_commnad} microvm@${vm}.service  sudo=True  timeout=120
    ${state}  ${substate}   Verify service status  service=microvm@${vm}.service  expected_state=active  expected_substate=running
    Log                     ${vm} is ${substate}    console=True
    Check if ssh is ready on vm   ${vm}
    [Teardown]   Run Keyword If   ${restore_sudoers}   Ensure Robot sudoers is installed in all VMs    skip_boot_check=True

Ensure Robot sudoers is installed in all VMs
    [Arguments]     ${skip_boot_check}=False
    Switch to vm    ${HOST}
    ${current_boot_id}    Run Command    cat /proc/sys/kernel/random/boot_id
    IF    '${ROBOT_SUDOERS_BOOT_ID}' == '${current_boot_id}' and not ${skip_boot_check}
        Log    Robot sudoers already installed in this boot, skipping    console=True
        RETURN
    END

    @{vm_list_with_host}    Get VM list    with_host=True
    ${robot_sudoers_install_script_remote}   Set Variable   /tmp/install_robot_sudoers.sh
    ${skipped_vms}    Create List

    # Start an installation in all reachable VMs and on host.
    FOR    ${vm}    IN    @{vm_list_with_host}
        TRY
            Switch to vm    ${vm}
        EXCEPT    AS    ${switch_error}
            Log               Skipping sudoers install in ${vm}: ${switch_error}   console=True
            Append To List    ${skipped_vms}    ${vm}
            CONTINUE
        END
        Log            Starting sudoers install in ${vm}    console=True
        Put File       ../test-files/install_robot_sudoers.sh    ${robot_sudoers_install_script_remote}
        Run Command    chmod 755 ${robot_sudoers_install_script_remote}
        Start Command  ${robot_sudoers_install_script_remote}    sudo=True    sudo_password=${PASSWORD}
    END
    FOR    ${vm}    IN    @{skipped_vms}
        Log Error    Sudoers installation failed    Sudoers not installed to ${vm}
    END
    # Check that installation has finished everywhere
    FOR    ${vm}    IN    @{vm_list_with_host}
        IF    $vm in $skipped_vms
            Log          Skipping sudoers install verification in ${vm} because install was skipped   console=True
            CONTINUE
        END
        Switch to vm    ${vm}
        ${install_out}    Read Command Output
        Should Contain    ${install_out}    __ROBOT_SUDOERS_INSTALL_DONE__    Sudoers install failed in ${vm}, output: ${install_out}
        Log               Sudoers install completed in ${vm}    console=True
    END
    Set Global Variable    ${ROBOT_SUDOERS_BOOT_ID}    ${current_boot_id}
