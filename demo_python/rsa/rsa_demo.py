"""
DEMO RSA + CHỮ KÝ SỐ (Người 4) — Chapter 30.7.3 và 30.7.4

Chạy:  python rsa_demo.py

Dùng số nguyên tố NHỎ để tính tay được trên slide. RSA thật dùng số
nguyên tố dài hàng trăm chữ số (khóa 2048 bit trở lên).
Ký hiệu theo sách: n = a × b, khóa mã hóa e, khóa giải mã d.
"""

from math import gcd


def buoc(tieu_de: str) -> None:
    print("\n" + "=" * 70 + f"\n{tieu_de}\n" + "=" * 70)


def tao_khoa(a: int, b: int, e: int):
    n = a * b
    phi = (a - 1) * (b - 1)
    assert gcd(e, phi) == 1, "e phải nguyên tố cùng nhau với (a-1)(b-1)"
    d = pow(e, -1, phi)            # d × e ≡ 1 (mod (a-1)(b-1))
    return n, phi, d


def main() -> None:
    # ------------------------------------------------------------------
    buoc("BƯỚC 1: TẠO CẶP KHÓA (ví dụ tính tay: a = 3, b = 11)")
    a, b, e = 3, 11, 3
    n, phi, d = tao_khoa(a, b, e)
    print(f"n = a × b             = {a} × {b} = {n}")
    print(f"(a-1)(b-1)            = {a-1} × {b-1} = {phi}")
    print(f"Chọn e nguyên tố cùng nhau với {phi}: e = {e}")
    print(f"Tìm d sao cho d×e ≡ 1 (mod {phi}): d = {d}   (kiểm tra: {d}×{e} = {d*e} = {d*e//phi}×{phi} + 1)")
    print(f"\n  KHÓA CÔNG KHAI (public)  = (e={e}, n={n})  -> công bố cho mọi người")
    print(f"  KHÓA RIÊNG     (private) = (d={d}, n={n})  -> chỉ chủ sở hữu biết")

    # ------------------------------------------------------------------
    buoc("BƯỚC 2: MÃ HÓA bằng khóa công khai của NGƯỜI NHẬN")
    P = 4
    C = pow(P, e, n)
    print(f"Bản rõ P = {P}")
    print(f"C = P^e mod n = {P}^{e} mod {n} = {P**e} mod {n} = {C}")

    buoc("BƯỚC 3: GIẢI MÃ bằng khóa riêng của người nhận")
    P2 = pow(C, d, n)
    print(f"P = C^d mod n = {C}^{d} mod {n} = {C**d} mod {n} = {P2}")
    print("=> Khôi phục đúng bản rõ." if P2 == P else "=> SAI!")

    print("\nKẻ nghe lén biết C, e, n nhưng muốn tìm d phải phân tích n ra thừa số a × b.")
    print(f"Với n = {n} thì dễ, nhưng với n dài 617 chữ số (RSA-2048) thì hiện nay không khả thi.")

    # ------------------------------------------------------------------
    buoc("BƯỚC 4: MÃ HÓA MỘT CHUỖI (ví dụ lớn hơn: a = 61, b = 53)")
    a, b, e = 61, 53, 17
    n, phi, d = tao_khoa(a, b, e)
    print(f"n = {n}, e = {e}, d = {d}")
    msg = "DB SECURITY"
    cipher = [pow(ord(ch), e, n) for ch in msg]
    plain = "".join(chr(pow(c, d, n)) for c in cipher)
    print(f"Bản rõ   : {msg}")
    print(f"Mã ASCII : {[ord(ch) for ch in msg]}")
    print(f"Bản mã   : {cipher}")
    print(f"Giải mã  : {plain}")

    # ------------------------------------------------------------------
    buoc("BƯỚC 5: CHỮ KÝ SỐ: ký bằng KHÓA RIÊNG, ai cũng kiểm tra được bằng KHÓA CÔNG KHAI")
    van_ban = "Chuyen 100 USD cho Bob"
    # Hàm băm đơn giản để dễ theo dõi (thực tế dùng SHA-256)
    h = sum(van_ban.encode()) % n
    chu_ky = pow(h, d, n)
    print(f"Văn bản           : {van_ban!r}")
    print(f"Digest h          : {h}")
    print(f"Chữ ký = h^d mod n: {chu_ky}      (chỉ người có d tạo ra được)")

    kiem_tra = pow(chu_ky, e, n)
    print(f"\nNgười nhận kiểm tra: chữ ký^e mod n = {kiem_tra}, digest của văn bản nhận được = {h}")
    print("=> HỢP LỆ: đúng người gửi, văn bản không bị sửa." if kiem_tra == h else "=> KHÔNG hợp lệ")

    gia_mao = "Chuyen 900 USD cho Bob"
    h2 = sum(gia_mao.encode()) % n
    print(f"\nKẻ gian sửa thành {gia_mao!r} nhưng giữ nguyên chữ ký cũ:")
    print(f"chữ ký^e mod n = {kiem_tra}, digest văn bản mới = {h2}")
    print("=> HỢP LỆ" if kiem_tra == h2 else "=> KHÔNG KHỚP: phát hiện văn bản đã bị sửa!")

    print("\nGhi chú: chữ ký phụ thuộc vào NỘI DUNG văn bản nên mỗi văn bản có chữ ký khác nhau;")
    print("sao chép chữ ký sang văn bản khác sẽ bị phát hiện (đúng ý mục 30.7.4).")


if __name__ == "__main__":
    main()
