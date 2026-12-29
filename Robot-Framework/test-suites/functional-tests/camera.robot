# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Documentation       Testing camera application

Library             Collections
Library             OperatingSystem
Library             String
Resource            ../../resources/file_keywords.resource
Resource            ../../resources/hardware/camera_keywords.resource
Resource            ../../resources/ssh.resource
Resource            ../../resources/system/vm_keywords.resource

Test Timeout        2 minutes

Test Tags           camera  pre-merge  bat  lenovo-x1  darter-pro  dell-7330


*** Variables ***
${VIDEO_DIR}    ${OUTPUT_DIR}/outputs/camera


*** Test Cases ***
Check Camera in VMs
    [Documentation]  Check that camera is not available by default
    [Tags]           SP-T235
    [Template]       Check Camera Availability In VM
    [Setup]          Set Camera VM List
    FOR  ${vm}  IN  @{camera_vms}
        ${vm}
    END

Record Video With Camera
    [Documentation]  Start Camera application and record short video
    [Tags]           SP-T236
    [Setup]          Attach integrated camera   ${BUSINESS_VM}
    Switch to vm            ${BUSINESS_VM}
    Remove file             /tmp/video*   sudo=True  rc_match=skip
    @{recorded_video_ids}   Create List
    ${listed_devices}       Run Command  v4l2-ctl --list-devices  sudo=True
    ${video_devices}        Get Regexp Matches  ${listed_devices}  (?im)(.*\\S*.*)(video)(\\d{1})  3
    Run Keyword If  "${video_devices}" == "[]"    FAIL  No Video devices identified. There should be some.

    FOR  ${id}  IN  @{video_devices}
        ${video}            Run Command  v4l2-ctl --device=/dev/video${id} --all  sudo=True
        # Check if video device is able to capture video
        ${video_caps}       Get Regexp Matches  ${video}  (?im)(.*\\S*Device Caps.*\\s*)(.*\\S*)  2
        IF  'Video Capture' in '${video_caps}[0]'
            Log To Console    Recording video${id} for 8 seconds
            Run Command       ffmpeg -i /dev/video${id} -t 8 -vcodec mpeg4 /tmp/video${id}.avi  timeout=15  sudo=True
            Append To List    ${recorded_video_ids}  ${id}
        END
    END

    FOR  ${id}  IN  @{recorded_video_ids}
        Verify Video File  ${id}
    END
    [Teardown]       Detach integrated camera


*** Keywords ***
Set Camera VM List
    @{vms}    Get VM list
    Set Suite Variable    @{camera_vms}    @{vms}

Check Camera Availability In VM
    [Arguments]     ${vm}
    Switch to vm    ${vm}
    Run Command    ls /dev/ | grep video    sudo=True    rc_match=not_equal    compare_rc=0

Verify Video File
    [Documentation]  Verify that file size is not 0 and that video is not all black
    [Arguments]  ${id}
    ${video_files}      Run Command  ls -la /tmp/
    Should Contain      ${video_files}  video${id}.avi
    ${out}              Run Command  du -sh /tmp/video${id}.avi
    ${size}             Get Regexp Matches  ${out}  (?m)(\\d{1,4})(.*\\s*video.*)  1
    Should Be True      ${size}[0] > 0  msg=Video was not properly captured.
    Verify Video Has Different Colors  /tmp/video${id}.avi  ${id}
    [Teardown]   Save video file   /tmp/video${id}.avi   ${id}

Verify Video Has Different Colors
    [Documentation]  Take frames from video and check that image is not all same color
    [Arguments]  ${video}  ${id}
    Remove file          /tmp/video_frame*   sudo=True  rc_match=skip
    # Save one frame from the video 1 second before it ends
    Run Command          ffmpeg -sseof -1 -i ${video} -frames:v 1 /tmp/video_frame%01d.png  sudo=True
    SSHLibrary.Get File  /tmp/video_frame1.png   ${VIDEO_DIR}/video_frame${id}.png
    Run                  magick ${VIDEO_DIR}/video_frame${id}.png -identify ${VIDEO_DIR}/colors.txt
    Should Not Be Empty  ${VIDEO_DIR}/colors.txt  Failed to identify colors

    # Check that all colors are not the same
    ${line}             Run  cat ${VIDEO_DIR}/colors.txt | tail -1
    ${color}            Get Regexp Matches  ${line}  (?im)(.*:)(\\s.\\d{1,3},\\d{1,3},\\d{1,3}.)(\\s.*\\s)(.*)  4
    ${all_lines}        Run  cat ${VIDEO_DIR}/colors.txt
    ${matching_lines}   Get Lines Containing String   ${all_lines}  ${color}[0]
    ${line_count}       Get Line Count  ${matching_lines}
    ${lines}            Run  wc ${VIDEO_DIR}/colors.txt -l
    ${splitted_lines}   Split String  ${lines}
    Should Be True      ${line_count} < (${splitted_lines}[0]-${1})  msg=Captured video contains only one color. Maybe lid is closed?

Save video file
    [Documentation]   Save the video for debugging. File is converted to mp4 because avi files are not saved from the agent.
    [Arguments]    ${video_file}  ${id}
    Run Command    ffmpeg -y -i ${video_file} -c copy /tmp/video${id}.mp4
    SSHLibrary.Get File  /tmp/video${id}.mp4   ${VIDEO_DIR}/video${id}.mp4
