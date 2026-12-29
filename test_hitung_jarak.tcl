# Jalankan di luar Surpac: tclsh test_hitung_jarak.tcl
# Objek Surpac (form, layer, string, segment) diganti tiruan.

set SCL_TRUE 1
proc SclCreateGuidoForm {handle form opsi} { uplevel 1 [list set $handle formTiruan] }
proc formTiruan {args} { set ::_status cancel }
proc SclGetActiveViewport {v} { uplevel 1 [list set $v vp] }
proc vp {cmd v} { uplevel 1 [list set $v swa] }
proc swa {cmd args} {
    if {$cmd eq "SclGetId"} { return "tes.str" }
    uplevel 1 [list set [lindex $args 0] strings]
}
# wadah: anak tiap objek; nilai: id, jumlah titik, 2dlength, 3dlength
proc objek {nama id anak {nilai {}}} {
    set ::anak($nama) $anak
    interp alias {} $nama {} panggil $nama $id $nilai
}
proc panggil {nama id nilai cmd args} {
    switch -- $cmd {
        SclGetId { return $id }
        SclCountItems { return [lindex $nilai 0] }
        SclGetValueByName { return [lindex $nilai [expr {[lindex $args 0] eq "2dlength" ? 1 : 2}]] }
        SclIterateFirst {
            set ::antrean(it_$nama) $::anak($nama)
            interp alias {} it_$nama {} maju it_$nama
            uplevel 1 [list set [lindex $args 0] it_$nama]
        }
        default { error "perintah tidak dikenal: $cmd" }
    }
}
proc maju {it cmd v} {
    if {![llength $::antrean($it)]} { return 0 }
    uplevel 1 [list set $v [lindex $::antrean($it) 0]]
    set ::antrean($it) [lrange $::antrean($it) 1 end]
    return 1
}
source [file join [file dirname [info script]] hitung_jarak.tcl]

objek a0 0 {} {5 136.6161 136.8404}
objek a1 1 {} {4 78.354 78.362}
objek b0 0 {} {2 8.89 8.892}
objek s1 1 {a0 a1}
objek s2 3003 {b0}
objek strings - {s1 s2}
set harapan {{tes.str 1 1 5 136.616 136.840} {tes.str 1 2 4 78.354 78.362} {tes.str 3003 1 2 8.890 8.892}}
if {[jarak::hitung] ne $harapan} { error "hasil: [jarak::hitung]" }

set csv [file join [file dirname [info script]] _tes_jarak]
jarak::jalankan $csv csv
set f [open $csv.csv]; set isi [read $f]; close $f
file delete $csv.csv
if {![string match "*tes.str,1,2,4,78.354,78.362*" $isi]} { error "isi CSV salah: $isi" }

if {[jarak::crc32 123456789] != 0xCBF43926} { error "crc32 salah" }

objek strings - {}
if {![catch {jarak::hitung}]} { error "layer kosong harus ditolak" }
puts OK
