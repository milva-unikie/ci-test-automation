# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Documentation       Regenerate the COSMIC Settings launch graph from saved results

Resource            ../../resources/performance_data_processing.resource
Variables           ../../lib/performance_thresholds.py

Test Tags           gui-app-launch-graphs


*** Test Cases ***
Plot Saved COSMIC Settings Launch Result
    [Documentation]    Regenerate the saved COSMIC Settings graph without running the app or adding a measurement.
    @{test_names}    Plot Saved App Launch Data
    ...    ${CURDIR}/../../config/apps.json
    ...    ${JOB}
    ...    ${DEVICE_TYPE}
    ...    ${static_thresholds}[app_launch_time]
    ...    ${static_thresholds}[app_launch_time_storedisk]
    Skip If    not $test_names    No saved app launch results to plot
    FOR    ${test_name}    IN    @{test_names}
        Log    <img src="${REL_PLOT_DIR}${DEVICE}_${test_name}.png" alt="${test_name}" width="1200">    HTML
    END
