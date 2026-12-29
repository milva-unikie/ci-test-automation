# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Documentation       Testing Network VM

Library             String
Resource            ../../resources/device_control.resource
Resource            ../../resources/network/wifi_keywords.resource
Resource            ../../resources/ssh/connection_keywords.resource
Resource            ../../resources/system/service_keywords.resource

Test Tags           net-vm  bat


*** Test Cases ***
Verify NetVM is started
    [Documentation]         Verify that NetVM is active and running
    [Tags]                  SP-T45  lenovo-x1  darter-pro  dell-7330  orin-agx  orin-agx-64  orin-nx  fmo
    [Setup]                 Switch to vm   ${HOST}
    Verify service status   service=${netvm_service}
    Check Network Availability      ${NET_VM}    expected_result=True    range=5
    [Teardown]              Reboot Orin if ssh connection dropped

Wifi passthrough into NetVM
    [Documentation]     Verify that wifi works inside netvm and internet is available
    [Tags]              SP-T101  lenovo-x1  darter-pro  dell-7330  orin-agx  orin-agx-64  lab-only
    [Setup]             Switch to vm   ${NET_VM}
    Configure wifi      ${TEST_WIFI_SSID}  TEST_WIFI_PSWD
    Get wifi IP
    Turn OFF WiFi       ${TEST_WIFI_SSID}
    Verify Wi-Fi disconnected
    Turn ON WiFi        ${TEST_WIFI_SSID}
    Verify Wi-Fi connection
    [Teardown]          Run Keywords  Remove Wifi configuration  ${TEST_WIFI_SSID}  AND  Close All Connections

Ethernet passthrough into NetVM
    [Documentation]     Verify that ethernet connection works inside netvm and internet is available
    [Tags]              SP-T490  pre-merge  lenovo-x1  darter-pro  dell-7330  orin-agx  orin-agx-64  orin-nx  lab-only
    [Setup]             Switch to vm   ${NET_VM}
    Check Network Availability   8.8.8.8   limit_freq=${False}   interface=eth

Verify NetVM PCI device passthrough
    [Documentation]     Verify that proper PCI devices have been passed through to the NetVM
    [Tags]              SP-T96  orin-agx  orin-agx-64  orin-nx
    [Setup]             Switch to vm   ${NET_VM}
    Verify microvm PCI device passthrough    vmname=${NET_VM}

Check net-vm hostname
    [Documentation]    Compare actual net-vm hostname with expected one from the config file,
    ...                It should never change.
    [Tags]             SP-T352  SP-T352-1  pre-merge  lenovo-x1  darter-pro  dell-7330  orin-agx  orin-agx-64  orin-nx  lab-only
    Switch to vm       ${NET_VM}
    Log                Comparing actual net-vm hostname ${NETVM_NAME} and expected ${STATIC_NETVM_NAME}     console=True
    Should Be Equal As Strings   ${NETVM_NAME}    ${STATIC_NETVM_NAME}    ignore_case=True
    ...                          msg=Actual NetVM hostname != Expected
    [Teardown]         Run Keyword If Test Failed    Check net-vm hostname failure

Verify native ethernet is present and in the same network as USB ethernet
    [Documentation]    Verify that native ethernet exists, both interfaces have IPs,
    ...                and belong to the same /24 subnet.
    [Tags]             SP-T491  pre-merge  darter-pro  lab-only
    ${usb_eth}         Get Interface name   usb-eth
    ${usb_ip}          Get VM IP            ${usb_eth}
    ${native_eth}      Get Interface name   native-eth
    ${native_ip}       Get VM IP            ${native_eth}
    Interfaces Should Be In Same Network    ${usb_ip}    ${native_ip}


*** Keywords ***
Interfaces Should Be In Same Network
    [Documentation]    Verify that two interfaces are in the same /24 subnet.
    [Arguments]        ${ip1}    ${ip2}
    ${ip1_net}         Evaluate    ".".join("${ip1}".split(".")[:3])
    ${ip2_net}         Evaluate    ".".join("${ip2}".split(".")[:3])
    Should Be Equal    ${ip1_net}    ${ip2_net}

Check net-vm hostname failure
    IF    ("storeDisk-debug-installer" in "${JOB}" and ("${DEVICE_TYPE}" == "darter-pro" or "${DEVICE_TYPE}" == "darter-sec-boot")) or ("intel-laptop-debug-installer" in "${JOB}" and "${DEVICE_TYPE}" == "x1-sec-boot")
        &{ids}    Create Dictionary
        ...    DarterPRO-prod=ghaf-3225688438
        ...    DarterPRO-rel=ghaf-2302431837
        ...    DarterPRO-dev=ghaf-3875859939
        ...    DarterSB-prod=ghaf-4054949261
        ...    LenovoSecBoot=ghaf-1081503030
        ${expected_wrong_name}    Get From Dictionary    ${ids}    ${SWITCH_BOT}
        IF    "${NETVM_NAME}" == "${expected_wrong_name}"
            SKIP   Known issue: SSRCSP-7997
        ELSE
            FAIL   Actual net-vm hostname: ${NETVM_NAME}, Should be: ${STATIC_NETVM_NAME}, Expected to fail with ${expected_wrong_name}
        END
    ELSE IF    "agx" in "${DEVICE_TYPE}"
        Log Error   AGX Hostname      Hostname was wrong (Actual net-vm hostname: ${NETVM_NAME}, Should be: ${STATIC_NETVM_NAME})
        SKIP        Known issue: SSRCSP-9287 (Actual net-vm hostname: ${NETVM_NAME}, Should be: ${STATIC_NETVM_NAME})
    END

Verify microvm PCI device passthrough
    [Documentation]     Verify that proper PCI devices have been passed through to the VM
    [Arguments]    ${vmname}
    Switch to vm   ${vmname}
    @{pciids}      Get list of PCI IDs
    Switch to vm   ${HOST}
    @{pcipassthrus}     Get microvm PCI passthrough list    vmname=${vmname}
    FOR    ${pcipass}    IN    @{pcipassthrus}
        ${pciidpass}     Get PCI ID from PCI Address    address=${pcipass}
	Log    Checking if PCI ID has been passed through to VM
	Should Contain    ${pciids}    ${pciidpass}
    END

Get list of PCI IDs
    [Documentation]     Runs lspci and returns VENDORID:DEVICEID pairs
    ...                 Pre-condition: requires active ssh connection to either
    ...                                host or one of the VMs, and ability run
    ...                                lspci in the target.
    ${cmd}     Set Variable    lspci -n | cut -d ' ' -f 4
    ${output}    Run Command    ${cmd}
    @{lines}     Split To Lines    ${output}
    RETURN       @{lines}

Get microvm PCI passthrough list
    [Documentation]     Returns PCI Addresses, like 0001:01:00.0
    ...                 Pre-condition: requires active ssh connection to ghaf host
    [Arguments]    ${vmname}
    ${output}      Run Command    cat /var/lib/microvms/${vmname}/booted/share/microvm/pci-devices   sudo=True
    @{lines}       Split To Lines    ${output}
    RETURN         @{lines}

Get PCI ID from PCI Address
    [Documentation]     Gets VENDORID:DEVICEID pair from sysfs
    [Arguments]     ${address}
    ${cmd}          Set Variable    VENDOR=$(cut -c 3-7 /sys/bus/pci/devices/${address}/vendor) && DEVICE=$(cut -c 3-7 /sys/bus/pci/devices/${address}/device) && echo "$VENDOR:$DEVICE"
    ${output}       Run Command    ${cmd}
    ${stripped}     Strip String    ${output}
    RETURN          ${stripped}
