# Path registration

Compares the retained incremental API with indexed bulk generation using identical operations.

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



__Input: 100 paths__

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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap; text-align: right">2.77 K</td>
    <td style="white-space: nowrap; text-align: right">0.36 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;401.11%</td>
    <td style="white-space: nowrap; text-align: right">0.24 ms</td>
    <td style="white-space: nowrap; text-align: right">1.60 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.108 K</td>
    <td style="white-space: nowrap; text-align: right">9.27 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;46.27%</td>
    <td style="white-space: nowrap; text-align: right">8.22 ms</td>
    <td style="white-space: nowrap; text-align: right">35.94 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap;text-align: right">2.77 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.108 K</td>
    <td style="white-space: nowrap; text-align: right">25.69x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">0.186 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">6.61 MB</td>
    <td>35.63x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">11.20 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">498.74 K</td>
    <td>44.52x</td>
  </tr>
</table>


__Input: 500 paths__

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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap; text-align: right">1.01 K</td>
    <td style="white-space: nowrap; text-align: right">0.99 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.57%</td>
    <td style="white-space: nowrap; text-align: right">0.92 ms</td>
    <td style="white-space: nowrap; text-align: right">1.54 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.00467 K</td>
    <td style="white-space: nowrap; text-align: right">213.94 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.04%</td>
    <td style="white-space: nowrap; text-align: right">207.76 ms</td>
    <td style="white-space: nowrap; text-align: right">274.49 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap;text-align: right">1.01 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.00467 K</td>
    <td style="white-space: nowrap; text-align: right">217.11x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">0.95 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">163.37 MB</td>
    <td>171.83x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">0.0593 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">12.35 M</td>
    <td>208.44x</td>
  </tr>
</table>


__Input: 1000 paths__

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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap; text-align: right">479.59</td>
    <td style="white-space: nowrap; text-align: right">0.00209 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;23.42%</td>
    <td style="white-space: nowrap; text-align: right">0.00200 s</td>
    <td style="white-space: nowrap; text-align: right">0.00303 s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.77</td>
    <td style="white-space: nowrap; text-align: right">1.29 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;47.98%</td>
    <td style="white-space: nowrap; text-align: right">1.05 s</td>
    <td style="white-space: nowrap; text-align: right">2.20 s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap;text-align: right">479.59</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.77</td>
    <td style="white-space: nowrap; text-align: right">619.69x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">1.96 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">652.70 MB</td>
    <td>333.12x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">0.118 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">49.36 M</td>
    <td>416.96x</td>
  </tr>
</table>


__Input: 2000 paths__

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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap; text-align: right">197.63</td>
    <td style="white-space: nowrap; text-align: right">0.00506 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;53.39%</td>
    <td style="white-space: nowrap; text-align: right">0.00478 s</td>
    <td style="white-space: nowrap; text-align: right">0.0140 s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.199</td>
    <td style="white-space: nowrap; text-align: right">5.04 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;0.00%</td>
    <td style="white-space: nowrap; text-align: right">5.04 s</td>
    <td style="white-space: nowrap; text-align: right">5.04 s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap;text-align: right">197.63</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap; text-align: right">0.199</td>
    <td style="white-space: nowrap; text-align: right">995.23x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">0.00394 GB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">2.55 GB</td>
    <td>646.39x</td>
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
    <td style="white-space: nowrap">indexed registration</td>
    <td style="white-space: nowrap">0.23 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">incremental registration</td>
    <td style="white-space: nowrap">197.10 M</td>
    <td>865.81x</td>
  </tr>
</table>