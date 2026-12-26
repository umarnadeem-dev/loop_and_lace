import 'package:flutter/material.dart';

import '../../models/user_address.dart';
import '../../services/address_service.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class AddressListScreen extends StatefulWidget {
  final VoidCallback onBack;
  final String? uid;
  final String? initialRecipientName;
  final String? initialPhone;
  final String? initialCity;
  final AddressService? addressService;

  const AddressListScreen({
    super.key,
    required this.onBack,
    this.uid,
    this.initialRecipientName,
    this.initialPhone,
    this.initialCity,
    this.addressService,
  });

  @override
  State<AddressListScreen> createState() => _AddressListScreenState();
}

class _AddressListScreenState extends State<AddressListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedTypeFilter = 'All';
  bool _isMutating = false;
  late Stream<List<UserAddress>> _addressesStream;

  static const List<String> _cities = [
    'Lahore',
    'Karachi',
    'Islamabad',
    'Rawalpindi',
    'Faisalabad',
    'Multan',
    'Peshawar',
    'Sialkot',
    'Gujranwala',
    'Quetta',
  ];

  static const List<String> _filterOptions = [
    'All',
    ...UserAddress.addressTypes,
  ];

  AddressService get _addressService =>
      widget.addressService ?? AddressService.instance;

  String get _resolvedUid =>
      widget.uid?.trim().isNotEmpty == true
          ? widget.uid!.trim()
          : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _addressesStream = _addressService.watchAddresses(_resolvedUid);
  }

  @override
  void didUpdateWidget(covariant AddressListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.addressService != widget.addressService) {
      _addressesStream = _addressService.watchAddresses(_resolvedUid);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<UserAddress> _applyFilters(List<UserAddress> addresses) {
    final query = _searchQuery.trim().toLowerCase();
    return addresses.where((addr) {
      if (_selectedTypeFilter != 'All' &&
          addr.addressType != _selectedTypeFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return addr.recipientName.toLowerCase().contains(query) ||
          addr.streetAddress.toLowerCase().contains(query) ||
          addr.area.toLowerCase().contains(query) ||
          addr.city.toLowerCase().contains(query) ||
          addr.postalCode.toLowerCase().contains(query) ||
          addr.floorNumber.toLowerCase().contains(query) ||
          addr.phone.toLowerCase().contains(query) ||
          addr.addressType.toLowerCase().contains(query);
    }).toList();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? const Color(0xFFD32F2F) : AppColors.sage,
      ),
    );
  }

  Future<void> _showAddEditAddressSheet({UserAddress? existingAddress}) async {
    final defaultCity = existingAddress?.city ??
        (widget.initialCity != null && _cities.contains(widget.initialCity)
            ? widget.initialCity!
            : 'Lahore');

    final resultMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddressFormSheet(
        existingAddress: existingAddress,
        uid: _resolvedUid,
        addressService: _addressService,
        cities: _cities,
        initialName: existingAddress?.recipientName ??
            (widget.initialRecipientName?.trim() ?? ''),
        initialPhone:
            existingAddress?.phone ?? (widget.initialPhone?.trim() ?? ''),
        initialCity:
            _cities.contains(defaultCity) ? defaultCity : _cities.first,
      ),
    );

    if (resultMessage != null && mounted) {
      _showSnackBar(resultMessage);
    }
  }

  Future<void> _confirmAndDelete(UserAddress addr) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Delete Address',
            style: AppTypography.serif(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            'Are you sure you want to delete "${addr.recipientName}" (${addr.addressType})?',
            style: AppTypography.sans(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Cancel',
                style: AppTypography.sans(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                'Delete',
                style: AppTypography.sans(
                  color: const Color(0xFFD32F2F),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await _addressService.deleteAddress(
        uid: _resolvedUid,
        addressId: addr.id,
      );
      _showSnackBar('Address deleted successfully!');
    } on AddressException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  Future<void> _setAsDefault(UserAddress addr) async {
    setState(() => _isMutating = true);
    try {
      await _addressService.setDefaultAddress(
        uid: _resolvedUid,
        addressId: addr.id,
      );
      _showSnackBar('Default delivery address updated!');
    } on AddressException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: AppColors.textPrimary,
          ),
          onPressed: widget.onBack,
        ),
        title: Text(
          'Saved Addresses',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            children: [
              // Search field
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                style: AppTypography.sans(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search by name, street, area, city...',
                  hintStyle: AppTypography.sans(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Address-type filter chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _filterOptions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final type = _filterOptions[index];
                    final isSelected = _selectedTypeFilter == type;
                    return ChoiceChip(
                      label: Text(type),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() => _selectedTypeFilter = type);
                      },
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.primary,
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.borderLight,
                      ),
                      labelStyle: AppTypography.sans(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        color:
                            isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                      showCheckmark: false,
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              if (_isMutating) ...[
                const LinearProgressIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.blush,
                ),
                const SizedBox(height: 10),
              ],

              Expanded(
                child: StreamBuilder<List<UserAddress>>(
                  stream: _addressesStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Unable to load saved addresses right now. Please try again.',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }

                    final allAddresses = snapshot.data ?? const [];
                    final filtered = _applyFilters(allAddresses);

                    if (allAddresses.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_off_outlined,
                                size: 44,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No saved addresses yet',
                                style: AppTypography.serif(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Add a delivery address to speed up your handmade orders.',
                                textAlign: TextAlign.center,
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (filtered.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No addresses match your search or filter.',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final addr = filtered[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: addr.isDefault
                                  ? AppColors.primary
                                  : AppColors.borderLight,
                              width: addr.isDefault ? 1.5 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.02),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.blush,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          addr.addressType,
                                          style: AppTypography.sans(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      if (addr.isDefault) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.sageLight,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Default Address',
                                            style: AppTypography.sans(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.sageDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (!addr.isDefault)
                                    TextButton(
                                      onPressed: _isMutating
                                          ? null
                                          : () => _setAsDefault(addr),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        'Set Default',
                                        style: AppTypography.sans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                addr.recipientName,
                                style: AppTypography.sans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                addr.fullAddress,
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Phone: ${addr.phone}',
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Divider(
                                height: 1,
                                color: AppColors.borderLight,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _showAddEditAddressSheet(
                                              existingAddress: addr,
                                            ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    label: Text(
                                      'Edit',
                                      style: AppTypography.sans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: _isMutating
                                        ? null
                                        : () => _confirmAndDelete(addr),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 16,
                                      color: Color(0xFFD32F2F),
                                    ),
                                    label: Text(
                                      'Delete',
                                      style: AppTypography.sans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFD32F2F),
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed:
                      _isMutating ? null : () => _showAddEditAddressSheet(),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                  label: const Text('Add New Address'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _buildStaticFormField({
  required String label,
  required TextEditingController controller,
  bool enabled = true,
  TextInputType keyboardType = TextInputType.text,
  String? hintText,
  String? Function(String?)? validator,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppTypography.sans(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
      const SizedBox(height: 4),
      TextFormField(
        controller: controller,
        enabled: enabled,
        keyboardType: keyboardType,
        validator: validator,
        style: AppTypography.sans(fontSize: 13, color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          hintText: hintText,
          hintStyle: AppTypography.sans(
            fontSize: 12,
            color: AppColors.textMuted,
          ),
          filled: true,
          fillColor: AppColors.surfaceWarm,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.borderLight),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.borderLight),
          ),
        ),
      ),
    ],
  );
}

class _AddressFormSheet extends StatefulWidget {
  final UserAddress? existingAddress;
  final String uid;
  final AddressService addressService;
  final List<String> cities;
  final String initialName;
  final String initialPhone;
  final String initialCity;

  const _AddressFormSheet({
    required this.existingAddress,
    required this.uid,
    required this.addressService,
    required this.cities,
    required this.initialName,
    required this.initialPhone,
    required this.initialCity,
  });

  @override
  State<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends State<_AddressFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _streetController;
  late final TextEditingController _areaController;
  late final TextEditingController _floorController;
  late final TextEditingController _postalController;

  late String _selectedCity;
  late String _selectedType;
  late bool _isDefault;
  bool _isSaving = false;
  String? _sheetError;

  bool get _isEditing => widget.existingAddress != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAddress;
    _nameController = TextEditingController(text: widget.initialName);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _streetController =
        TextEditingController(text: existing?.streetAddress ?? '');
    _areaController = TextEditingController(text: existing?.area ?? '');
    _floorController = TextEditingController(text: existing?.floorNumber ?? '');
    _postalController =
        TextEditingController(text: existing?.postalCode ?? '54000');
    _selectedCity = widget.initialCity;
    _selectedType = existing?.addressType ?? 'Home';
    _isDefault = existing?.isDefault ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    _areaController.dispose();
    _floorController.dispose();
    _postalController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _sheetError = null;
    });

    final payload = UserAddress(
      id: widget.existingAddress?.id ?? '',
      addressType: _selectedType,
      recipientName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      streetAddress: _streetController.text.trim(),
      area: _areaController.text.trim(),
      city: _selectedCity,
      postalCode: _postalController.text.trim(),
      floorNumber: _floorController.text.trim(),
      isDefault: _isDefault,
      createdAt: widget.existingAddress?.createdAt,
    );

    try {
      if (_isEditing) {
        await widget.addressService.updateAddress(
          uid: widget.uid,
          address: payload,
        );
      } else {
        await widget.addressService.addAddress(
          uid: widget.uid,
          address: payload,
        );
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        _isEditing
            ? 'Address updated successfully!'
            : 'Address added successfully!',
      );
    } on AddressException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _sheetError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _sheetError = 'Unable to save address right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Address' : 'Add New Address',
                    style: AppTypography.serif(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Address Type',
                style: AppTypography.sans(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: UserAddress.addressTypes.map((lbl) {
                  final isSel = _selectedType == lbl;
                  return ChoiceChip(
                    label: Text(lbl),
                    selected: isSel,
                    onSelected: _isSaving
                        ? null
                        : (val) {
                            if (val) setState(() => _selectedType = lbl);
                          },
                    backgroundColor: AppColors.surfaceWarm,
                    selectedColor: AppColors.primary,
                    labelStyle: AppTypography.sans(
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      color: isSel ? Colors.white : AppColors.textPrimary,
                    ),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              _buildStaticFormField(
                label: 'Recipient Full Name',
                controller: _nameController,
                enabled: !_isSaving,
                hintText: 'e.g. Ayesha Noor',
                validator: (val) => (val == null || val.trim().length < 2)
                    ? 'Enter recipient full name'
                    : null,
              ),
              const SizedBox(height: 10),
              _buildStaticFormField(
                label: 'Phone Number',
                controller: _phoneController,
                enabled: !_isSaving,
                keyboardType: TextInputType.phone,
                hintText: 'e.g. +92 300 1234567',
                validator: (val) {
                  final digits = (val ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                  return digits.length < 7
                      ? 'Enter a valid phone number'
                      : null;
                },
              ),
              const SizedBox(height: 10),
              _buildStaticFormField(
                label: 'Street / House / Building',
                controller: _streetController,
                enabled: !_isSaving,
                hintText: 'e.g. House 14-B, Main Boulevard',
                validator: (val) => (val == null || val.trim().length < 3)
                    ? 'Enter street or house details'
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildStaticFormField(
                      label: 'Floor / Apt (Optional)',
                      controller: _floorController,
                      enabled: !_isSaving,
                      hintText: 'e.g. 2nd Floor',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStaticFormField(
                      label: 'Area / Sector',
                      controller: _areaController,
                      enabled: !_isSaving,
                      hintText: 'e.g. Gulberg III',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'City',
                          style: AppTypography.sans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWarm,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedCity,
                              isExpanded: true,
                              items: widget.cities.map((city) {
                                return DropdownMenuItem(
                                  value: city,
                                  child: Text(
                                    city,
                                    style: AppTypography.sans(
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: _isSaving
                                  ? null
                                  : (val) {
                                      if (val != null) {
                                        setState(() => _selectedCity = val);
                                      }
                                    },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStaticFormField(
                      label: 'Postal Code',
                      controller: _postalController,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.number,
                      hintText: 'e.g. 54000',
                      validator: (val) => (val == null || val.trim().length < 4)
                          ? 'Enter valid postal code'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Set as default delivery address',
                    style: AppTypography.sans(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Switch(
                    value: _isDefault,
                    activeThumbColor: AppColors.primary,
                    onChanged: _isSaving
                        ? null
                        : (val) => setState(() => _isDefault = val),
                  ),
                ],
              ),
              if (_sheetError != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF9A9A)),
                  ),
                  child: Text(
                    _sheetError!,
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: const Color(0xFFC62828),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          _isEditing ? 'Update Address' : 'Save Address',
                          style: AppTypography.sans(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
