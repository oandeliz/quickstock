enum ChannelType {
  customerStore('customer_store', 'Customer Inquiry'),
  customerDriver('customer_driver', 'Driver Transit'),
  internalStaff('internal_staff', 'Staff Room');

  const ChannelType(this.wireValue, this.displayLabel);

  final String wireValue;
  final String displayLabel;

  static ChannelType fromWireValue(String value) {
    return switch (value.trim().toLowerCase()) {
      'customer_store' || 'customerstore' => ChannelType.customerStore,
      'customer_driver' || 'customerdriver' => ChannelType.customerDriver,
      'internal_staff' || 'internalstaff' => ChannelType.internalStaff,
      _ => ChannelType.customerStore,
    };
  }
}

