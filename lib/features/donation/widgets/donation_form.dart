import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/categories/category_picker.dart';
import 'package:cherry_mvp/features/categories/item_details.dart';
import 'package:cherry_mvp/features/categories/item_fields.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/config/app_colors.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/utils/donor_discount_state_store.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/features/categories/category_view_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/donation/donation_view_model.dart';
import 'package:cherry_mvp/features/donation/models/donation_form_model.dart';
import 'package:cherry_mvp/features/donation/models/donation_model.dart';
import 'package:cherry_mvp/features/donation/models/postage_size_info.dart';
import 'package:cherry_mvp/features/donation/widgets/donation_options.dart';
import 'package:cherry_mvp/features/donation/widgets/donation_form_field.dart';
import 'package:cherry_mvp/features/donation/widgets/donation_dropdown_field.dart';

class DonationForm extends StatefulWidget {
  final List<XFile>? selectedImages;
  final VoidCallback? onClearImages;
  final ValueChanged<bool>? onSubmittingChanged;
  final Charity? initialCharity;
  final Widget? photos;
  final bool useCatalogue;
  final ListingChoice? initialItem;

  const DonationForm({
    super.key,
    this.selectedImages,
    this.onClearImages,
    this.onSubmittingChanged,
    this.initialCharity,
    this.photos,
    this.useCatalogue = FeatureFlags.listingCategories,
    this.initialItem,
  });

  @override
  DonationFormState createState() => DonationFormState();
}

class DonationFormState extends State<DonationForm> {
  ItemDetails? _item;

  void _choose(ListingChoice choice) {
    final previous = _item;
    if (!choice.approved) return;
    if (previous?.choice.path == choice.path &&
        previous?.choice.parent.id == choice.parent.id &&
        previous?.choice.maternity == choice.maternity) {
      return;
    }
    selectedCategory = choice.breadcrumb;
    selectedCategoryId = choice.parent.id;
    _item = previous?.reclassify(choice) ?? ItemDetails(choice);
    _applyItem();
  }

  void _applyItem() {
    selectedQuality = _item!.quality;
    selectedSize = _item!.wireSize;
  }

  @override
  void didUpdateWidget(DonationForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedImages != widget.selectedImages) _item?.evidence = false;
  }

  final _formKey = GlobalKey<FormState>();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _addToCollectionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();

  String selectedCategory = '';
  String selectedCategoryId = '';
  String selectedCondition = '';
  String selectedQuality = '';
  String selectedSize = '';
  PostageSizeInfo? selectedPostageSize;
  bool isSwitchedOpenToOtherCharity = false;
  bool isSwitchedOpenToOffer = false;
  bool isSwitchedApplicableBuyerDiscounts = false;

  Charity? selectedCharity;
  bool _isSubmitting = false;
  final _hideUnimplementedFeatures = true;

  @override
  void initState() {
    super.initState();
    if (widget.useCatalogue && widget.initialItem != null) _choose(widget.initialItem!);
    final initial = widget.initialCharity;
    if (initial != null &&
        initial.id.trim().isNotEmpty &&
        initial.name.trim().isNotEmpty) {
      selectedCharity = initial;
    }
  }

  bool get hasDraftContent =>
      (widget.selectedImages?.isNotEmpty ?? false) ||
      _titleController.text.isNotEmpty ||
      _descriptionController.text.isNotEmpty ||
      _addToCollectionController.text.isNotEmpty ||
      _priceController.text.isNotEmpty ||
      selectedCategoryId.isNotEmpty ||
      selectedCondition.isNotEmpty ||
      selectedQuality.isNotEmpty ||
      selectedSize.isNotEmpty ||
      selectedPostageSize != null ||
      (selectedCharity != null && selectedCharity?.id != widget.initialCharity?.id) ||
      isSwitchedOpenToOtherCharity ||
      isSwitchedOpenToOffer ||
      isSwitchedApplicableBuyerDiscounts;

  void toggleSwitchOpenToOtherCharity(bool value) {
    setState(() => isSwitchedOpenToOtherCharity = value);
  }

  void toggleSwitchOpenToOffer(bool value) {
    setState(() => isSwitchedOpenToOffer = value);
  }

  void toggleSwitchApplicableBuyerDiscounts(bool value) {
    setState(() => isSwitchedApplicableBuyerDiscounts = value);
  }

  double _parseEnteredPrice() {
    final rawInput = _priceController.text.trim();
    if (rawInput.isEmpty) {
      return 0.0;
    }
    return double.tryParse(rawInput.replaceAll('£', '')) ?? 0.0;
  }

  DonationRequest _buildDonationRequest() {
    if (selectedPostageSize == null) {
      throw ArgumentError('Postage size must be selected');
    }
    return DonationRequest(
      name: _titleController.text,
      description: _item?.description(_descriptionController.text) ?? _descriptionController.text,
      subcategoryId: _item?.choice.path,
      categoryConfirmation: _item?.choice.confirmation,
      categoryId: selectedCategoryId,
      charityId: selectedCharity?.id ?? '',
      quality: selectedQuality,
      size: selectedSize,
      postageSizeId: selectedPostageSize!.id,
      donation: _parseEnteredPrice(),
      price: _parseEnteredPrice(),
      localImages: widget.selectedImages == null ? null : List<XFile>.unmodifiable(widget.selectedImages!),
    );
  }

  void _clearForm() {
    _titleController.clear();
    _descriptionController.clear();
    _addToCollectionController.clear();
    _priceController.clear();
    setState(() {
      _item = null;
      selectedCategory = '';
      selectedCategoryId = '';
      selectedCondition = '';
      selectedQuality = '';
      selectedSize = '';
      selectedPostageSize = null;
      selectedCharity = null;
      isSwitchedOpenToOtherCharity = false;
      isSwitchedOpenToOffer = false;
      isSwitchedApplicableBuyerDiscounts = false;
    });
    widget.onClearImages?.call();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _addToCollectionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DonationViewModel>(
      builder: (context, donationViewModel, child) {
        final categoryField = _SelectionField(
          label: 'Category',
          value: _item?.choice.breadcrumb,
          onTap: () async {
            if (_isSubmitting) return;
            final result = await pickCategory(context, selling: true);
            if (mounted && result != null) setState(() => _choose(result));
          },
        );
        if (widget.useCatalogue && _item == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Text('What would you like to give?', style: Theme.of(context).textTheme.headlineSmall),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Text(
                  'Choose a category to see which photos and details buyers need. For several items, choose Bundles in their category.',
                ),
              ),
              categoryField,
            ],
          );
        }
        return Form(
          key: _formKey,
          child: Column(
            children: [
              if (widget.useCatalogue) categoryField,
              if (_item case final item?) ...[
                Padding(padding: const EdgeInsets.all(16), child: Text(item.photoHint)),
                ?widget.photos,
              ],
              DonationFormField(
                validator: _item == null ? null : EditListingDraft.validateTitle,
                controller: _titleController,
                hintText: titleHintText,
                title: AppStrings.titleText,
                hintIcon: Icons.add_circle_outline,
              ),
              DonationFormField(
                controller: _descriptionController,
                onChanged: _item == null ? null : (_) => setState(() {}),
                validator: _item == null ? null : EditListingDraft.validateDescription,
                hintText: _item == null ? descriptionHintText : 'Describe any faults, alterations or wear.',
                title: AppStrings.descriptionText,
                hintIcon: Icons.add_circle_outline,
                minLines: 2,
              ),

              if (!widget.useCatalogue)
                Consumer<CategoryViewModel>(
                  builder: (context, categoryViewModel, child) {
                    return _SelectionField(
                      label: categoryHintText,
                      value: selectedCategory.isNotEmpty ? selectedCategory : null,
                      onTap: () async {
                        final Category? result = await donationViewModel.navigateToCategoryPage(selectedCategoryId);

                        if (result != null) {
                          setState(() {
                            selectedCategory = result.name;
                            selectedCategoryId = result.id;
                          });
                        }
                      },
                    );
                  },
                ),

              Consumer<CharityViewModel>(
                builder: (context, charityViewModel, child) {
                  return _SelectionField(
                    label: AppStrings.charityText,
                    value: selectedCharity?.name,
                    onTap: () async {
                      final Charity? result = await donationViewModel.navigateToCharityPage(selectedCharity?.id);

                      if (result != null) {
                        setState(() => selectedCharity = result);
                      }
                    },
                  );
                },
              ),

              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
                child: TextFormField(
                  controller: _priceController,
                  decoration: InputDecoration(
                    labelText: AppStrings.priceText,
                    hintText: '0.00',
                    prefixText: '£',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                    ),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  validator: (value) {
                    final input = value?.trim() ?? '';
                    if (input.isEmpty) {
                      return 'Please enter a price';
                    }
                    final parsed = double.tryParse(input);
                    if (parsed == null) {
                      return 'Please enter a valid price';
                    }
                    if (parsed <= 0) {
                      return 'Price must be greater than 0';
                    }
                    return null;
                  },
                  onTapUpOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                ),
              ),
              if (_item case final item?)
                ItemFields(
                  key: ObjectKey(item),
                  item: item,
                  photos: widget.selectedImages?.length ?? 0,
                  notes: () => _descriptionController.text,
                  onChanged: () => setState(_applyItem),
                )
              else ...[
                DonationDropdownField(
                  formFieldsHintText: qualityHintText,
                  dropdownList: qualityDropdownList,
                  onChanged: (val) => setState(() => selectedQuality = val!),
                  selectedValue: selectedQuality.isNotEmpty ? selectedQuality : null,
                ),

                DonationDropdownField(
                  formFieldsHintText: sizeHintText,
                  dropdownList: sizeDropdownList,
                  onChanged: (val) => setState(() => selectedSize = val!),
                  selectedValue: selectedSize.isNotEmpty ? selectedSize : null,
                ),
              ],
              _SelectionField(
                label: postageSizeHintText,
                value: selectedPostageSize?.size.label,
                onTap: () async {
                  final PostageSizeInfo? result = await donationViewModel.navigateToPostageSizePage(
                    selectedPostageSize,
                  );

                  if (result != null) {
                    if (mounted) {
                      setState(() {
                        if (selectedPostageSize?.id != result.id) _item?.parcelFits = false;
                        selectedPostageSize = result;
                      });
                    }
                  }
                },
              ),
              if (_item?.choice.bundle == true && selectedPostageSize != null)
                FormField<bool>(
                  key: ValueKey((_item, selectedPostageSize!.id)),
                  validator: (_) => _item!.parcelFits ? null : 'Check that everything fits in one parcel.',
                  builder: (state) => CheckboxListTile(
                    value: _item!.parcelFits,
                    title: const Text('The whole bundle fits the selected parcel size and weight.'),
                    subtitle: state.hasError
                        ? Text(state.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error))
                        : null,
                    onChanged: (v) {
                      _item!.parcelFits = v ?? false;
                      state.didChange(v);
                      state.validate();
                    },
                  ),
                ),
              if (!_hideUnimplementedFeatures) ...[
                DonationFormField(
                  controller: _addToCollectionController,
                  hintText: addToCollectionHintText,
                  title: addToCollectionText,
                  suffixIcon: Icons.add,
                  validator: validateOptionalDonationFormFields,
                ),
                DonationOptions(
                  isSwitchedOpenToOtherCharity: isSwitchedOpenToOtherCharity,
                  toggleSwitchOpenToOtherCharity: toggleSwitchOpenToOtherCharity,
                  isSwitchedOpenToOffer: isSwitchedOpenToOffer,
                  toggleSwitchOpenToOffer: toggleSwitchOpenToOffer,
                  isSwitchedApplicableBuyerDiscounts: isSwitchedApplicableBuyerDiscounts,
                  toggleSwitchApplicableBuyerDiscounts: toggleSwitchApplicableBuyerDiscounts,
                ),
              ],
              if (FeatureFlags.showDeferredControls)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.thoughtsOnUpload,
                          softWrap: true,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {},
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.grey),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 0,
                          ),
                        ),
                        child: Text(
                          AppStrings.giveFeedback,
                          style: TextStyle(color: AppColors.grey, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: _isSubmitting || donationViewModel.status.type == StatusType.loading
                    ? const Center(child: CircularProgressIndicator())
                    : SizedBox(
                        height: 56,
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () async {
                            if (_isSubmitting) return;
                            if (_formKey.currentState!.validate()) {
                              final priceText = _priceController.text.trim();

                              // Validate required dropdowns
                              if (priceText.isEmpty || selectedQuality.isEmpty || selectedSize.isEmpty) {
                                Fluttertoast.showToast(
                                  msg: AppStrings.pleaseSelectAllDropdowns,
                                );
                                return;
                              }
                              if (selectedCategoryId.trim().isEmpty) {
                                Fluttertoast.showToast(
                                  msg: AppStrings.pleaseSelectCategory,
                                );
                                return;
                              }
                              if (selectedCharity == null) {
                                Fluttertoast.showToast(
                                  msg: AppStrings.pleaseSelectCharity,
                                );
                                return;
                              }
                              if (selectedPostageSize == null) {
                                Fluttertoast.showToast(
                                  msg: AppStrings.pleaseChoosePostageSize,
                                );
                                return;
                              }
                              if (widget.selectedImages == null || widget.selectedImages!.isEmpty) {
                                Fluttertoast.showToast(msg: AppStrings.pleaseAddPhoto);
                                return;
                              }
                              final request = _buildDonationRequest();
                              final navigator = context.read<NavigationProvider>();
                              final uploadNavigator = Navigator.of(context);
                              final uploadRoute = ModalRoute.of(context);
                              setState(() => _isSubmitting = true);
                              widget.onSubmittingChanged?.call(true);
                              try {
                                await donationViewModel.submitDonation(request);
                                if (!mounted || uploadRoute?.isActive != true) return;

                                if (donationViewModel.status.type == StatusType.success &&
                                    donationViewModel.lastSubmission != null) {
                                  if (FeatureFlags.showDonorDiscounts) {
                                    await DonorDiscountStateStore.setDonorDiscountState(
                                      donationViewModel.lastSubmission!.id,
                                      isSwitchedApplicableBuyerDiscounts,
                                    );
                                    if (!mounted || uploadRoute?.isActive != true) return;
                                  }
                                  _clearForm();
                                  donationViewModel.resetStatus();
                                  // Close any selection screen opened while the upload was pending.
                                  uploadNavigator.popUntil((route) => route == uploadRoute);
                                  await donationViewModel.showDonationSuccess();
                                  if (!mounted || uploadRoute?.isCurrent != true) return;
                                  // Complete either the Give dialog or the named upload route.
                                  navigator.goBack(true);
                                } else if (donationViewModel.status.type == StatusType.failure) {
                                  final errorMessage =
                                      donationViewModel.submissionMessage ?? AppStrings.unexpectedErrorOccurred;
                                  Fluttertoast.showToast(
                                    msg: errorMessage,
                                    backgroundColor: Colors.red,
                                    textColor: Colors.white,
                                  );
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _isSubmitting = false);
                                  widget.onSubmittingChanged?.call(false);
                                }
                              }
                            }
                          },
                          child: const Text(
                            AppStrings.submitDonation,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SelectionField extends StatelessWidget {
  const _SelectionField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final display = value ?? AppStrings.selectOptionText;
    final isPlaceholder = value == null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.chevron_right),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              display,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isPlaceholder ? theme.hintColor : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
