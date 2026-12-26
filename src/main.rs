use std::cell::RefCell;
use std::ffi::{c_char, CStr, CString};
#[derive(PartialEq)]
struct Item {
    file: bool,
    value: CString,
}
type Lists = [Vec<Item>; 2];
thread_local! { static DATA:RefCell<Lists>=RefCell::new(Default::default()); }
fn insert(list: &mut Vec<Item>, item: Item) {
    if item.value.as_bytes().len() > 65536 || item.value.as_bytes().is_empty() {
        return;
    }
    if !item.file && item.value.to_string_lossy().trim().is_empty() {
        return;
    }
    list.retain(|i| i != &item);
    list.insert(0, item);
    list.truncate(50);
}
#[no_mangle]
unsafe extern "C" fn add(tab: usize, file: bool, p: *const c_char) {
    if !p.is_null() {
        DATA.with(|d| {
            insert(
                &mut d.borrow_mut()[tab],
                Item {
                    file,
                    value: CStr::from_ptr(p).into(),
                },
            )
        })
    }
}
#[no_mangle]
extern "C" fn count(tab: usize) -> usize {
    DATA.with(|d| d.borrow()[tab].len())
}
#[no_mangle]
unsafe extern "C" fn read_item(tab: usize, index: usize, file: *mut bool) -> *const c_char {
    DATA.with(|d| {
        let data = d.borrow();
        let item = &data[tab][index];
        *file = item.file;
        item.value.as_ptr()
    })
}
#[no_mangle]
extern "C" fn erase(tab: usize, index: usize) {
    DATA.with(|d| {
        let mut data = d.borrow_mut();
        let list = &mut data[tab];
        if index == usize::MAX {
            list.clear()
        } else if index < list.len() {
            list.remove(index);
        }
    })
}
extern "C" {
    fn run_panel();
}
fn main() {
    unsafe { run_panel() }
}
#[test]
fn history() {
    let mut v = vec![];
    for n in 0..60 {
        insert(
            &mut v,
            Item {
                file: false,
                value: CString::new(n.to_string()).unwrap(),
            },
        )
    }
    insert(
        &mut v,
        Item {
            file: false,
            value: CString::new("20").unwrap(),
        },
    );
    assert_eq!(v.len(), 50);
    assert_eq!(v[0].value.as_bytes(), b"20");
}

#[test]
fn skip_blank_only() {
    let mut list = Vec::new();
    for text in [" ", "\t\r\n", "\u{a0}\u{2003}", "  code\n"] {
        insert(
            &mut list,
            Item {
                file: false,
                value: CString::new(text).unwrap(),
            },
        );
    }
    assert_eq!(list.len(), 1);
    assert_eq!(list[0].value.as_bytes(), b"  code\n");
}
