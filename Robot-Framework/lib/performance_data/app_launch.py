import csv
import json
import logging
from pathlib import Path

import matplotlib.pyplot as plt

from performance_data.plotting_helpers import save_plot, start_plot


class AppLaunchProcessor:
    MAX_PLOT_DATA_POINTS = 45
    MIN_PLOT_BUILD_NUMBER = 10_000

    def __init__(self, processing):
        self.processing = processing

    def _read_indexed_metric_csv(self, test_name, metric_index):
        with open(
            f"{self.processing.data_dir}{self.processing.device}_{test_name}.csv",
            'r',
        ) as csvfile:
            lines = csv.reader(csvfile)
            logging.info("Reading data from csv file...")

            build_counter = {}
            data = {"commit": [], "metric": []}

            for row in lines:
                build = str(row[0])
                if build in build_counter:
                    build_counter[build] += 1
                    modified_build = f"{build}-{build_counter[build]}"
                else:
                    build_counter[build] = 0
                    modified_build = build
                data['commit'].append(modified_build)
                try:
                    val = float(row[metric_index])
                except (IndexError, ValueError, TypeError):
                    val = float('nan')
                data['metric'].append(val)

        return data

    def read_applaunch_csv_and_plot(self, test_name, threshold):
        threshold = float(threshold)
        raw_data = self._read_indexed_metric_csv(test_name, 1)
        latest_launch_time = raw_data['metric'][-1]
        plot_data = [
            (build, metric)
            for build, metric in zip(raw_data['commit'], raw_data['metric'])
            if self._has_plot_build_number(build)
        ]
        raw_data = {
            'commit': [build for build, _ in plot_data],
            'metric': [metric for _, metric in plot_data],
        }
        self.processing.stats.trim_plot_data(raw_data, self.MAX_PLOT_DATA_POINTS)
        data = {
            'commit': raw_data['commit'],
            'launch_time': raw_data['metric'],
        }

        start_plot((20, 15))
        plt.subplot(1, 1, 1)
        plt.ticklabel_format(axis='y', style='plain')

        for key, value in data.items():
            if key != 'commit':
                plt.plot(range(len(data['commit'])), value, marker='o', linestyle='-', label=key)

        x = range(len(data['commit']))
        plt.plot(x, [threshold] * len(x), color='red', linestyle='dotted', linewidth=2)
        plt.ylim(0, 10)
        plt.legend(title="App launching time", loc="lower left", ncol=3)
        plt.yticks(range(0, 11), fontsize=14)
        plt.title(f'{test_name}', loc='right', fontweight="bold", fontsize=16)
        plt.grid(True)
        plt.xticks(range(len(data['commit'])), data['commit'], rotation=90, fontsize=10)
        save_plot(
            self.processing.plot_dir,
            self.processing.device,
            test_name,
            close=True,
        )

        return False if latest_launch_time > threshold else True

    def plot_saved_app_launch_data(
        self,
        apps_file,
        job,
        device_type,
        default_threshold,
        storedisk_threshold,
    ):
        with open(apps_file, encoding='utf-8') as apps_json:
            apps = json.load(apps_json)

        test_name = 'Start COSMIC Settings via GUI'
        csv_file = Path(self.processing.data_dir) / f'{self.processing.device}_{test_name}.csv'
        if not csv_file.is_file():
            return []

        app = next(
            (app for app in apps.values() if app.get('display_name') == 'COSMIC Settings'),
            {},
        )
        if 'storeDisk' in job:
            threshold = storedisk_threshold
        else:
            app_thresholds = app.get('app_launch_time_thresholds', default_threshold)
            threshold = self.processing.get_app_launch_threshold(
                app_thresholds,
                default_threshold,
                job,
                device_type,
            )

        self.read_applaunch_csv_and_plot(test_name, threshold)
        return [test_name]

    def _has_plot_build_number(self, build):
        try:
            build_number = int(build.split('-', 1)[0])
        except ValueError:
            return False
        return build_number >= self.MIN_PLOT_BUILD_NUMBER
