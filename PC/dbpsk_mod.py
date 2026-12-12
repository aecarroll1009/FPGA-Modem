#!/usr/bin/env python3
# -*- coding: utf-8 -*-

#
# SPDX-License-Identifier: GPL-3.0
#
# GNU Radio Python Flow Graph
# Title: DBPSK modulator
# Description: Turns frame.bin from make_frame.py into frame.wav: DBPSK, 1500 baud, 10.7 kHz carrier, 48 kHz
# GNU Radio version: 3.10.12.0

from gnuradio import analog
from gnuradio import blocks
import pmt
from gnuradio import digital
from gnuradio import gr
from gnuradio.filter import firdes
from gnuradio.fft import window
import sys
import signal
from argparse import ArgumentParser
from gnuradio.eng_arg import eng_float, intx
from gnuradio import eng_notation
import threading




class dbpsk_mod(gr.top_block):

    def __init__(self):
        gr.top_block.__init__(self, "DBPSK modulator", catch_exceptions=True)
        self.flowgraph_started = threading.Event()

        ##################################################
        # Variables
        ##################################################
        self.sps = sps = 32
        self.samp_rate = samp_rate = 48000
        self.out_file = out_file = 'frame.wav'
        self.in_file = in_file = 'frame.bin'
        self.fc = fc = 10700

        ##################################################
        # Blocks
        ##################################################

        self.unpack = blocks.packed_to_unpacked_bb(1, gr.GR_MSB_FIRST)
        self.src = blocks.file_source(gr.sizeof_char*1, in_file, False, 0, 0)
        self.src.set_begin_tag(pmt.PMT_NIL)
        self.sink = blocks.wavfile_sink(
            out_file,
            1,
            samp_rate,
            blocks.FORMAT_WAV,
            blocks.FORMAT_PCM_16,
            False
            )
        self.rep = blocks.repeat(gr.sizeof_float*1, sps)
        self.mix = blocks.multiply_vff(1)
        self.diff = digital.diff_encoder_bb(2, digital.DIFF_DIFFERENTIAL)
        self.carrier = analog.sig_source_f(samp_rate, analog.GR_COS_WAVE, fc, 0.5, 0, 0)
        self.c2s = digital.chunks_to_symbols_bf([1, -1], 1)


        ##################################################
        # Connections
        ##################################################
        self.connect((self.c2s, 0), (self.rep, 0))
        self.connect((self.carrier, 0), (self.mix, 1))
        self.connect((self.diff, 0), (self.c2s, 0))
        self.connect((self.mix, 0), (self.sink, 0))
        self.connect((self.rep, 0), (self.mix, 0))
        self.connect((self.src, 0), (self.unpack, 0))
        self.connect((self.unpack, 0), (self.diff, 0))


    def get_sps(self):
        return self.sps

    def set_sps(self, sps):
        self.sps = sps
        self.rep.set_interpolation(self.sps)

    def get_samp_rate(self):
        return self.samp_rate

    def set_samp_rate(self, samp_rate):
        self.samp_rate = samp_rate
        self.carrier.set_sampling_freq(self.samp_rate)

    def get_out_file(self):
        return self.out_file

    def set_out_file(self, out_file):
        self.out_file = out_file
        self.sink.open(self.out_file)

    def get_in_file(self):
        return self.in_file

    def set_in_file(self, in_file):
        self.in_file = in_file
        self.src.open(self.in_file, False)

    def get_fc(self):
        return self.fc

    def set_fc(self, fc):
        self.fc = fc
        self.carrier.set_frequency(self.fc)




def main(top_block_cls=dbpsk_mod, options=None):
    tb = top_block_cls()

    def sig_handler(sig=None, frame=None):
        tb.stop()
        tb.wait()

        sys.exit(0)

    signal.signal(signal.SIGINT, sig_handler)
    signal.signal(signal.SIGTERM, sig_handler)

    tb.start()
    tb.flowgraph_started.set()

    tb.wait()


if __name__ == '__main__':
    main()
