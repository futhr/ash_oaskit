# Replacing tag descriptions

Each name occurs twice. Compare successive modifiers with a single batch on a document with 100 paths.

Recorded at 2026-12-29T06:09:07.263974Z with `mix bench`.
AshOaskit 0.5.1,
Benchee 1.5.1,
benchee_markdown 0.3.4.

Inputs and correctness checks are outside timed work. Scenarios run serially
with 2 seconds of warmup, 5 seconds of runtime measurement,
1 second of memory measurement, and
1 second of reduction measurement. Slow scenarios may collect
few samples; these measurements are observations, not guarantees.

Memory results measure allocations in the benchmarked process, not peak resident
memory or allocations in other processes. See [methodology](../benchmarks.md).


## System

Benchmark suite executing on the following system:

<table style="width: 1%">
  <tr>
    <th style="width: 1%; white-space: nowrap">Operating System</th>
    <td>macOS</td>
  </tr><tr>
    <th style="white-space: nowrap">CPU Information</th>
    <td style="white-space: nowrap">Apple M5 Pro</td>
  </tr><tr>
    <th style="white-space: nowrap">Number of Available Cores</th>
    <td style="white-space: nowrap">4</td>
  </tr><tr>
    <th style="white-space: nowrap">Available Memory</th>
    <td style="white-space: nowrap">48 GB</td>
  </tr><tr>
    <th style="white-space: nowrap">Elixir Version</th>
    <td style="white-space: nowrap">1.20.4</td>
  </tr><tr>
    <th style="white-space: nowrap">Erlang Version</th>
    <td style="white-space: nowrap">29.0.4</td>
  </tr>
</table>

## Configuration

Benchmark suite executing with the following configuration:

<table style="width: 1%">
  <tr>
    <th style="width: 1%">:time</th>
    <td style="white-space: nowrap">5 s</td>
  </tr><tr>
    <th>:parallel</th>
    <td style="white-space: nowrap">1</td>
  </tr><tr>
    <th>:warmup</th>
    <td style="white-space: nowrap">2 s</td>
  </tr>
</table>

## Statistics



__Input: 10 edits__

Run Time

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Deviation</th>
    <th style="text-align: right">Median</th>
    <th style="text-align: right">99th&nbsp;%</th>
  </tr>

  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap; text-align: right">28.21 K</td>
    <td style="white-space: nowrap; text-align: right">35.45 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;74.22%</td>
    <td style="white-space: nowrap; text-align: right">31.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">104.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap; text-align: right">2.35 K</td>
    <td style="white-space: nowrap; text-align: right">425.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;290.03%</td>
    <td style="white-space: nowrap; text-align: right">325.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1822.92 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap;text-align: right">28.21 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap; text-align: right">2.35 K</td>
    <td style="white-space: nowrap; text-align: right">12.0x</td>
  </tr>

</table>



Memory Usage

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap">0.113 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap">1.06 MB</td>
    <td>9.4x</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap">14.69 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap">134.99 K</td>
    <td>9.19x</td>
  </tr>
</table>


__Input: 100 edits__

Run Time

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Deviation</th>
    <th style="text-align: right">Median</th>
    <th style="text-align: right">99th&nbsp;%</th>
  </tr>

  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap; text-align: right">8.94 K</td>
    <td style="white-space: nowrap; text-align: right">0.112 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;716.55%</td>
    <td style="white-space: nowrap; text-align: right">0.0847 ms</td>
    <td style="white-space: nowrap; text-align: right">0.21 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap; text-align: right">0.129 K</td>
    <td style="white-space: nowrap; text-align: right">7.76 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;48.74%</td>
    <td style="white-space: nowrap; text-align: right">6.80 ms</td>
    <td style="white-space: nowrap; text-align: right">30.52 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap;text-align: right">8.94 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap; text-align: right">0.129 K</td>
    <td style="white-space: nowrap; text-align: right">69.38x</td>
  </tr>

</table>



Memory Usage

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap">0.28 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap">19.78 MB</td>
    <td>71.57x</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">one batch</td>
    <td style="white-space: nowrap">0.0324 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual tags</td>
    <td style="white-space: nowrap">2.25 M</td>
    <td>69.37x</td>
  </tr>
</table>