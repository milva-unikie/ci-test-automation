# SPDX-FileCopyrightText: 2022-2026 Technology Innovation Institute (TII)
# SPDX-License-Identifier: Apache-2.0


*** Settings ***
Library             ../../lib/output_parser.py
Library             String
Resource            ../file_keywords.resource
Resource            ../ssh.resource


*** Variables ***
${AUDIO_DIR}        ${OUTPUT_DIR}/outputs/audio


*** Keywords ***
Record Audio And Verify
    [Documentation]  Record short audio with pulseaudio tool.
    ...    Verify audio clip is longer than ${expected_duration}, has higher bitrate than ${expected_bitrate} and higher mean volume than ${volume_limit}.
    [Arguments]      ${vm}  ${audiofile}=record_${vm}.wav  ${expected_bitrate}=1000  ${expected_duration}=2  ${volume_limit}=-40  ${sudo}=True
    IF   '${vm}' == '${GUI_VM}'
        Switch to vm   ${vm}  ${USER_LOGIN}
        ${sudo}        Set Variable   False
    ELSE
        Switch to vm   ${vm}
    END
    Log To Console         Recording audio file
    Run Command            sh -c 'parecord -r /tmp/${audiofile} & sleep 5 && pkill parecord && chown ghaf:ghaf /tmp/${audiofile}'    sudo=${sudo}   timeout=15   rc_match=skip
    SSHLibrary.Get File    /tmp/${audiofile}  ${AUDIO_DIR}/${audiofile}
    Check Audio Duration   ${AUDIO_DIR}/${audiofile}    ${expected_duration}
    IF   ${expected_duration} != 0
        Check Bitrate          ${AUDIO_DIR}/${audiofile}    ${expected_bitrate}
        Check Mean Volume Level      ${AUDIO_DIR}/${audiofile}    ${volume_limit}
    END
    [Teardown]   Remove file   /tmp/${audiofile}  sudo=${sudo}

Play Audio And Verify
    [Documentation]  Play ${sample_file} in ${vm} and record the audio output to ${record_file} with monitor microphone.
    ...   Verify that the mean volume of ${sample_file} and ${record_file} is within ${tolerance} and that the mean volume of ${sample_file} is higher than ${volume_limit}.
    [Arguments]     ${vm}  ${record_file}=play_${vm}.wav  ${sample_file}=wind.wav  ${tolerance}=2.0  ${volume_limit}=-30  ${sudo}=True
    Switch to vm    ${vm}
    Put File        ../test-files/${sample_file}   /tmp
    Remove file     /tmp/${record_file}    sudo=True  rc_match=skip
    ${duration}     Get Duration   ../test-files/${sample_file}
    IF   '${vm}' == '${GUI_VM}'
        Switch to vm   ${vm}  ${USER_LOGIN}
        ${sudo}        Set Variable   False
    END
    ${sources}      Run Command    pactl list short sources
    ${source_id}    Get Monitor Microphone Source    ${sources}

    Log To Console  Playing audio and recording it
    # Play sound and record it with mic simultaneously
    Run Command   sh -c 'paplay /tmp/${sample_file} & parecord -r /tmp/${record_file} -d ${source_id} & sleep 2.5 && sleep ${duration} && pkill parecord'  sudo=${sudo}
    SSHLibrary.Get File   /tmp/${record_file}    ${AUDIO_DIR}/${record_file}

    Check Audio Duration      ${AUDIO_DIR}/${record_file}    expected_duration=${duration}
    Check Mean Volume Level   ${AUDIO_DIR}/${record_file}    ${volume_limit}
    Compare Mean Volumes      ../test-files/${sample_file}   ${AUDIO_DIR}/${record_file}   ${tolerance}

    [Teardown]   Remove file   /tmp/${record_file}   sudo=${sudo}

Get Mean Volume
    [Arguments]   ${file}   ${log}=True
    ${out}        Run   ffmpeg -i ${file} -filter:a volumedetect -f null /dev/null
    Log           ${out}
    ${mean}       Extract Mean Volume   ${out}
    Log           Mean volume of ${file} is ${mean}  console=${log}
    RETURN        ${mean}

Check Mean Volume Level
    [Documentation]   Check that mean volume of ${file} is higher than ${volume_limit}
    [Arguments]   ${file}   ${volume_limit}
    ${mean}       Get mean Volume   ${file}   log=False
    Should Be True    ${mean} > ${volume_limit}    Audio file is too quiet, mean volume ${mean} dB (should be > ${volume_limit} dB)

Compare Mean Volumes
    [Documentation]   Check that the mean volumes of ${file1} and ${file2} are within ${tolerance} of each other
    [Arguments]   ${file1}   ${file2}   ${tolerance}
    ${mean1}    Get Mean Volume    ${file1}
    ${mean2}    Get Mean Volume    ${file2}
    ${diff}   Evaluate   abs(${mean1} - ${mean2})
    Should Be True    ${diff} <= ${tolerance}    Audio files differ too much (difference ${diff} dB, tolerance ${tolerance} dB)

Get Duration
    [Arguments]   ${file}
    ${out}        Run   ffmpeg -i ${file}
    Log           ${out}
    ${duration}   Get Audio Duration In Seconds   ${out}
    RETURN        ${duration}

Check Audio Duration
    [Documentation]  Check that ${audiofile} is longer than ${expected_duration}
    [Arguments]      ${audiofile}  ${expected_duration}
    ${duration}      Get Duration   ${audiofile}
    Should Be True   ${duration} >= ${expected_duration}

Get Bitrate
    [Arguments]   ${file}
    ${out}        Run   ffmpeg -i ${file}
    Log           ${out}
    ${bitrate}    Get Regexp Matches  ${out}  (?im)(bitrate: )(\\d{1,4})  2
    RETURN        ${bitrate}[0]

Check Bitrate
    [Documentation]  Check that ${audiofile} has higher bitrate than ${expected_bitrate}
    [Arguments]      ${audiofile}  ${expected_bitrate}
    ${bitrate}       Get Bitrate   ${audiofile}
    Should Be True   ${bitrate} > ${expected_bitrate}

Get volume level
    [Documentation]   Get and return current volume value
    [Setup]           Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    ${pamixer}        Search nix store   pamixer
    ${volume}         Run Command    ${pamixer}/bin/pamixer --get-volume
    RETURN            ${volume}

Get mute status
    [Documentation]   Get and return current mute status
    [Setup]           Switch to vm    ${GUI_VM}  user=${USER_LOGIN}
    ${pamixer}        Search nix store   pamixer
    ${mute}           Run Command    ${pamixer}/bin/pamixer --get-mute
    RETURN            ${mute}

Set volume
    [Documentation]   Set volume to ${volume_to_set}
    [Arguments]       ${volume_to_set}
    [Setup]           Switch to vm    ${GUI_VM}
    ${path}           Search nix store   pamixer
    Run Command       ${path}/bin/pamixer --set-volume ${volume_to_set}  sudo=True
    ${volume}         Run Command    ${path}/bin/pamixer --get-volume
    Log               Volume is ${volume}   console=True
    Should Be Equal   ${volume_to_set}    ${volume}
