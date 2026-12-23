# scoreboard_de10lite.sdc : constraint timing DE10-Lite (TimeQuest)
create_clock -name clk50 -period 20.000 [get_ports MAX10_CLK1_50]
derive_clock_uncertainty

# tombol/saklar asinkron (disinkronkan di core); display & LED lambat
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*] LEDR[*] GPIO_BUZZ}]
