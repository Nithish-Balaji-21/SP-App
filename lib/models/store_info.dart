class StoreInfo {
  const StoreInfo({
    this.shopName = 'STATE PHARMACY',
    this.address =
        '10, Kamarajar Bus Stand, North-West Municipal Complex, Dindigul.',
    this.phone = '+91 9865605061',
    this.dlNo = 'DL.No:2561 / MDU 20-21',
  });

  final String shopName;
  final String address;
  final String phone;
  final String dlNo;

  factory StoreInfo.fromMap(Map<String, dynamic> map) {
    return StoreInfo(
      shopName: (map['shop_name'] as String? ?? '').trim().isEmpty
          ? 'STATE PHARMACY'
          : (map['shop_name'] as String).trim(),
      address: (map['address'] as String? ?? '').trim().isEmpty
          ? '10, Kamarajar Bus Stand, North-West Municipal Complex, Dindigul.'
          : (map['address'] as String).trim(),
      phone: (map['phone'] as String? ?? '').trim().isEmpty
          ? '+91 9865605061'
          : (map['phone'] as String).trim(),
      dlNo: (map['dl_no'] as String? ?? '').trim().isEmpty
          ? 'DL.No:2561 / MDU 20-21'
          : (map['dl_no'] as String).trim(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'shop_name': shopName.trim(),
      'address': address.trim(),
      'phone': phone.trim(),
      'dl_no': dlNo.trim(),
    };
  }

  StoreInfo copyWith({
    String? shopName,
    String? address,
    String? phone,
    String? dlNo,
  }) {
    return StoreInfo(
      shopName: shopName ?? this.shopName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      dlNo: dlNo ?? this.dlNo,
    );
  }
}
