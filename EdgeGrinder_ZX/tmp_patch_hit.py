p=r"C:/Users/Admin/Documents/GitHub/DivGMX.ai/EdgeGrinder_ZX/Combat.asm"
t=open(p,'r',encoding='utf-8',newline='').read()
old = "hit_test_ship:\r\n\tld a,(ship_x)\r\n\tsub 2\r\n\tld e,a\r\n\tld a,(ship_y)\r\n\tsub 10\r\n\tld d,a\r\n\tld bc,#0614\r\n\tcall overlap"
new = "hit_test_ship:\r\n\tld a,(ship_x)\r\n\tadd a,1\r\n\tld e,a\r\n\tld a,(ship_y)\r\n\tsub 8\r\n\tld d,a\r\n\tld bc,#0410\r\n\tcall overlap"
assert old in t, 'NOT FOUND'
open(p,'w',encoding='utf-8',newline='').write(t.replace(old,new))
print('ok')
