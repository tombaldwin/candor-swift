// The libIndexStore C API, as FUNCTION-POINTER TYPES only (typer lane T1b). candor-swift never links libIndexStore: the
// reader (Sources/CandorCore/Typer/IndexStoreReader.swift) dlopens the OPERATOR's toolchain copy and binds these symbols
// by name, so a missing library is a disclosed `noStore`, not a launch failure. Declarations written from the API the
// Python reader binds (candor umbrella bin/swift_indexstore.py); nothing here is copied from a header.
#ifndef CANDOR_CINDEXSTORE_H
#define CANDOR_CINDEXSTORE_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct { const char *data; size_t length; } candor_indexstore_string_ref_t;
typedef void *candor_indexstore_t;
typedef void *candor_indexstore_error_t;
typedef void *candor_indexstore_unit_reader_t;
typedef void *candor_indexstore_unit_dependency_t;
typedef void *candor_indexstore_record_reader_t;
typedef void *candor_indexstore_occurrence_t;
typedef void *candor_indexstore_symbol_t;
typedef void *candor_indexstore_symbol_relation_t;

typedef bool (*candor_indexstore_applier_t)(void *context, void *item);

typedef candor_indexstore_t (*candor_fn_store_create)(const char *path, candor_indexstore_error_t *error);
typedef void (*candor_fn_store_dispose)(candor_indexstore_t);
typedef const char *(*candor_fn_error_get_description)(candor_indexstore_error_t);
typedef candor_indexstore_unit_reader_t (*candor_fn_unit_reader_create)(candor_indexstore_t, const char *name,
                                                                         candor_indexstore_error_t *error);
typedef void (*candor_fn_unit_reader_dispose)(candor_indexstore_unit_reader_t);
typedef candor_indexstore_string_ref_t (*candor_fn_unit_reader_get_string)(candor_indexstore_unit_reader_t);
typedef void (*candor_fn_unit_reader_get_modification_time)(candor_indexstore_unit_reader_t, int64_t *seconds,
                                                             int64_t *nanoseconds);
typedef bool (*candor_fn_unit_reader_dependencies_apply_f)(candor_indexstore_unit_reader_t, void *context,
                                                           candor_indexstore_applier_t applier);
typedef int (*candor_fn_unit_dependency_get_kind)(candor_indexstore_unit_dependency_t);
typedef candor_indexstore_string_ref_t (*candor_fn_unit_dependency_get_string)(candor_indexstore_unit_dependency_t);
typedef candor_indexstore_record_reader_t (*candor_fn_record_reader_create)(candor_indexstore_t, const char *name,
                                                                             candor_indexstore_error_t *error);
typedef void (*candor_fn_record_reader_dispose)(candor_indexstore_record_reader_t);
typedef bool (*candor_fn_record_reader_occurrences_apply_f)(candor_indexstore_record_reader_t, void *context,
                                                            candor_indexstore_applier_t applier);
typedef candor_indexstore_symbol_t (*candor_fn_occurrence_get_symbol)(candor_indexstore_occurrence_t);
typedef uint64_t (*candor_fn_occurrence_get_roles)(candor_indexstore_occurrence_t);
typedef void (*candor_fn_occurrence_get_line_col)(candor_indexstore_occurrence_t, unsigned *line, unsigned *column);
typedef bool (*candor_fn_occurrence_relations_apply_f)(candor_indexstore_occurrence_t, void *context,
                                                       candor_indexstore_applier_t applier);
typedef uint64_t (*candor_fn_symbol_relation_get_roles)(candor_indexstore_symbol_relation_t);
typedef candor_indexstore_symbol_t (*candor_fn_symbol_relation_get_symbol)(candor_indexstore_symbol_relation_t);
typedef candor_indexstore_string_ref_t (*candor_fn_symbol_get_string)(candor_indexstore_symbol_t);
typedef int (*candor_fn_symbol_get_int)(candor_indexstore_symbol_t);

#endif
