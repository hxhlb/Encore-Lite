// PHPickerConfiguration.Selection has two more cases since iOS 17, which report each tap while the picker is open. iOS 16's
// picker reports once, at the end: .continuous is .default (0) to it, .continuousAndOrdered is .ordered (1).
.section __TEXT,__const
.p2align 2
.globl _$s8PhotosUI21PHPickerConfigurationV9SelectionO10continuousyA2EmFWC
_$s8PhotosUI21PHPickerConfigurationV9SelectionO10continuousyA2EmFWC: .long 0
.globl _$s8PhotosUI21PHPickerConfigurationV9SelectionO20continuousAndOrderedyA2EmFWC
_$s8PhotosUI21PHPickerConfigurationV9SelectionO20continuousAndOrderedyA2EmFWC: .long 1
